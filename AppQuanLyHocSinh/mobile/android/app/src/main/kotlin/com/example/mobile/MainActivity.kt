package com.example.mobile

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import com.example.mobile.FingerprintPlugin

// Use FlutterFragmentActivity so plugins that require a FragmentActivity (like local_auth)
// work correctly on Android.
class MainActivity : FlutterFragmentActivity() {
	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)
		// Register the fingerprint platform channel helper (scaffold). Replace stub logic in the plugin with
		// vendor SDK calls when integrating a real fingerprint reader.
		FingerprintPlugin.registerWith(flutterEngine)
	}
}
