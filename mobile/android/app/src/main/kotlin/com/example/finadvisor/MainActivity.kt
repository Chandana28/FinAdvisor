package com.example.finadvisor

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var audioInputHandler: AudioInputHandler

    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        audioInputHandler = AudioInputHandler(this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "truenorthspend/input",
        ).setMethodCallHandler(audioInputHandler)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        audioInputHandler.onRequestPermissionsResult(
            requestCode,
            grantResults,
        )
    }

    override fun onPause() {
        if (::audioInputHandler.isInitialized) audioInputHandler.onBackground()
        super.onPause()
    }

    override fun onDestroy() {
        if (::audioInputHandler.isInitialized) audioInputHandler.dispose()
        super.onDestroy()
    }
}
