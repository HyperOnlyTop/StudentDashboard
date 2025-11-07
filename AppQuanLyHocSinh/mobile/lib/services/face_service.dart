import 'dart:typed_data';
import 'package:image/image.dart' as img_lib;
import 'package:tflite_flutter/tflite_flutter.dart';

class FaceService {
  Interpreter? _interpreter;
  bool _loaded = false;
  int _inputH = 112;
  int _inputW = 112;
  int _embSize = 192;

  static final FaceService instance = FaceService._internal();
  FaceService._internal();

  Future<void> loadModel() async {
    if (_loaded) return;
    final candidates = [
      'assets/models/mobilefacenet.tflite',
      'models/mobilefacenet.tflite',
      'mobilefacenet.tflite'
    ];
    Interpreter? interp;
    for (final c in candidates) {
      try {
        interp = await Interpreter.fromAsset(c);
        break;
      } catch (_) {}
    }
    if (interp == null) throw Exception('TFLite model not found in assets');
    _interpreter = interp;
    try {
      final input = _interpreter!.getInputTensor(0);
      final shape = input.shape;
      if (shape.length >= 4) {
        _inputH = shape[1];
        _inputW = shape[2];
      }
      final out = _interpreter!.getOutputTensor(0);
      final oshape = out.shape;
      if (oshape.length >= 2) _embSize = oshape[1];
    } catch (_) {}
    _loaded = true;
  }

  Future<List<double>> getEmbeddingFromBytes(Uint8List bytes) async {
    if (!_loaded) await loadModel();
    final image = img_lib.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');
    final resized = img_lib.copyResize(image, width: _inputW, height: _inputH);

    // Prepare input [1,H,W,3]
    final input = List.filled(1, List.generate(_inputH, (_) => List.generate(_inputW, (_) => List.filled(3, 0.0))));
    for (int y = 0; y < _inputH; y++) {
      for (int x = 0; x < _inputW; x++) {
        final p = resized.getPixel(x, y);
        final r = img_lib.getRed(p) / 255.0;
        final g = img_lib.getGreen(p) / 255.0;
        final b = img_lib.getBlue(p) / 255.0;
        input[0][y][x][0] = r * 2 - 1.0;
        input[0][y][x][1] = g * 2 - 1.0;
        input[0][y][x][2] = b * 2 - 1.0;
      }
    }

    final output = List.filled(1, List.filled(_embSize, 0.0));
    _interpreter!.run(input, output);
    final emb = List<double>.from(output[0].map((e) => (e as num).toDouble()));
    return emb;
  }
}
