import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img_lib;
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';
import 'dart:convert';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';

class FaceEnrollScreen extends StatefulWidget {
  final String studentId;
  const FaceEnrollScreen({super.key, required this.studentId});

  @override
  State<FaceEnrollScreen> createState() => _FaceEnrollScreenState();
}

class _FaceEnrollScreenState extends State<FaceEnrollScreen> {
  bool _busy = false;
  String? _previewPath;
  Interpreter? _interpreter;
  bool _modelLoaded = false;
  int _inputH = 112;
  int _inputW = 112;
  int _embeddingSize = 192; // default guess

  @override
  void initState() {
    super.initState();
    _loadModel();
  }

  Future<void> _loadModel() async {
    try {
      // Try common asset keys. The asset path must match the entry in pubspec.yaml.
      final candidates = [
        'assets/models/mobilefacenet.tflite',
        'models/mobilefacenet.tflite',
        'mobilefacenet.tflite',
      ];
      Exception? lastErr;
      for (final name in candidates) {
        try {
          _interpreter = await Interpreter.fromAsset(name);
          debugPrint('Loaded tflite model from asset: $name');
          break;
        } catch (e) {
          lastErr = e as Exception;
          continue;
        }
      }
      if (_interpreter == null) throw lastErr ?? Exception('Model asset not found');
      // Try to read input/output tensor shapes to adapt preprocessing
      try {
        final inputTensor = _interpreter!.getInputTensor(0);
        final shape = inputTensor.shape; // e.g. [1,112,112,3]
        if (shape.length >= 4) {
          _inputH = shape[1];
          _inputW = shape[2];
        }
        final outTensor = _interpreter!.getOutputTensor(0);
        final outShape = outTensor.shape; // e.g. [1,192]
        if (outShape.length >= 2) _embeddingSize = outShape[1];
      } catch (e) {
        // ignore - keep defaults
      }
      if (mounted) setState(() {
        _modelLoaded = true;
      });
    } catch (e) {
      // Model not available
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load model: $e')));
      }
    }
  }

  Future<void> _captureAndEnroll() async {
    if (!_modelLoaded || _interpreter == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Model not loaded. Place mobile/assets/models/mobilefacenet.tflite and run flutter pub get.')));
      return;
    }

    final picker = ImagePicker();
    final XFile? photo = await picker.pickImage(source: ImageSource.camera, imageQuality: 85, preferredCameraDevice: CameraDevice.front);
    if (photo == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No image captured or permission denied')));
      return;
    }
    setState(() {
      _busy = true;
      _previewPath = photo.path;
    });

    try {
      final bytes = await File(photo.path).readAsBytes();
      // decode and resize to model input size
      img_lib.Image? image = img_lib.decodeImage(bytes);
      if (image == null) throw Exception('Failed to decode image');
      final img = img_lib.copyResize(image, width: _inputW, height: _inputH);

      // Prepare input tensor as Float32List with normalization [-1,1]
      final inputBuffer = Float32List(_inputH * _inputW * 3);
      int idx = 0;
      for (int y = 0; y < _inputH; y++) {
        for (int x = 0; x < _inputW; x++) {
          final p = img.getPixel(x, y);
          final r = img_lib.getRed(p) / 255.0;
          final g = img_lib.getGreen(p) / 255.0;
          final b = img_lib.getBlue(p) / 255.0;
          inputBuffer[idx++] = (r * 2 - 1.0).toDouble();
          inputBuffer[idx++] = (g * 2 - 1.0).toDouble();
          inputBuffer[idx++] = (b * 2 - 1.0).toDouble();
        }
      }

  if (_interpreter == null) throw Exception('Model not loaded');

      // Prepare output buffer
      final output = List.filled(1, List.filled(_embeddingSize, 0.0));

      try {
        // Try running with nested lists (previous approach)
        _interpreter!.run([inputBuffer], output);
      } catch (e) {
        // Fallback: try the older nested-list shape the interpreter may accept
        final nested = List.filled(1, List.generate(_inputH, (_) => List.generate(_inputW, (_) => List.filled(3, 0.0))));
        idx = 0;
        for (int y = 0; y < _inputH; y++) {
          for (int x = 0; x < _inputW; x++) {
            nested[0][y][x][0] = inputBuffer[idx++];
            nested[0][y][x][1] = inputBuffer[idx++];
            nested[0][y][x][2] = inputBuffer[idx++];
          }
        }
        _interpreter!.run(nested, output);
      }

      final List<double> embedding = List<double>.from(output[0].map((e) => (e as num).toDouble()));

      // send embedding to backend
      final resp = await Api.post('/api/students/${widget.studentId}/face', {'embedding': embedding}, auth: true);
      if (resp.statusCode == 200) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Face enrolled successfully')));
        Navigator.of(context).pop(true);
      } else if (resp.statusCode == 409) {
        // duplicate
        String msg = 'Face already registered to another account.';
        try {
          final parsed = jsonDecode(resp.body);
          if (parsed['matchingStudentId'] != null) msg += ' Matching id: ${parsed['matchingStudentId']}';
        } catch (_) {}
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Enroll failed: $msg')));
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Enroll failed: ${resp.body}')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Face Enrollment',
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (_previewPath != null) ...[
              Image.file(File(_previewPath!)),
              const SizedBox(height: 12),
            ],
            ElevatedButton.icon(
              onPressed: (_busy || !_modelLoaded) ? null : _captureAndEnroll,
              icon: const Icon(Icons.camera_alt),
              label: Text(_busy ? 'Processing...' : 'Capture & Enroll Face'),
            ),
            const SizedBox(height: 12),
            const Text('This will capture a face photo, compute an on-device embedding and send it to the server.'),
            const SizedBox(height: 12),
            if (!_modelLoaded) Card(
              color: Colors.yellow[50],
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('Model missing', style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(height: 6),
                    Text('Place a MobileFaceNet TFLite model at:'),
                    SizedBox(height: 4),
                    SelectableText('mobile/assets/models/mobilefacenet.tflite'),
                    SizedBox(height: 6),
                    Text('If you need a demo model, ask me and I will provide a download link.'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    try {
      _interpreter?.close();
    } catch (_) {}
    _interpreter = null;
    super.dispose();
  }
}
