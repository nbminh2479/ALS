package com.als.als_mobile

import android.content.Context
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.als.als_mobile/volume_button"
    private var methodChannel: MethodChannel? = null

    private val handler = Handler(Looper.getMainLooper())
    private var isVolumeDownHeld = false
    private var longPressTriggered = false
    private var isRecording = false // Trạng thái đang ghi âm

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        enableHighRefreshRate()
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            if (call.method == "resetRecordingState") {
                isRecording = false
                longPressTriggered = false
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        enableHighRefreshRate()
    }

    private fun enableHighRefreshRate() {
        try {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.R) {
                val currentDisplay = display
                if (currentDisplay != null) {
                    val modes = currentDisplay.supportedModes
                    var maxMode = modes[0]
                    for (mode in modes) {
                        if (mode.refreshRate > maxMode.refreshRate) {
                            maxMode = mode
                        }
                    }
                    val layoutParams = window.attributes
                    layoutParams.preferredDisplayModeId = maxMode.modeId
                    window.attributes = layoutParams
                }
            } else if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.M) {
                val layoutParams = window.attributes
                layoutParams.preferredRefreshRate = 60.0f
                window.attributes = layoutParams
            }
        } catch (e: Exception) {
            // Safe fallback
        }
    }

    private var initialVolume = -1

    private val longPressRunnable = Runnable {
        if (isVolumeDownHeld && !isRecording) {
            longPressTriggered = true
            isRecording = true

            // Khôi phục lại âm lượng gốc nếu hệ thống / TalkBack làm giảm âm lượng trong 1.5s giữ phím
            if (initialVolume >= 0) {
                try {
                    val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, initialVolume, 0)
                } catch (_: Exception) {}
            }

            methodChannel?.invokeMethod("onVoiceCommandActivated", null)
        }
    }

    private var lastKeyDownTime: Long = 0

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) {
            val now = System.currentTimeMillis()
            if (now - lastKeyDownTime < 350) {
                return true
            }
            lastKeyDownTime = now

            if (isRecording) {
                return true
            }

            if (!isVolumeDownHeld) {
                isVolumeDownHeld = true
                longPressTriggered = false
                try {
                    val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    initialVolume = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                } catch (_: Exception) {}
                handler.removeCallbacks(longPressRunnable)
                handler.postDelayed(longPressRunnable, 1500)
            }
            return true // Consume event to prevent immediate volume change
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) {
            isVolumeDownHeld = false
            handler.removeCallbacks(longPressRunnable)

            if (isRecording) {
                isRecording = false
                longPressTriggered = false
                methodChannel?.invokeMethod("onVoiceCommandDeactivated", null)
            } else {
                // Short press bình thường: actually decrease volume
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                audioManager.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_LOWER, AudioManager.FLAG_SHOW_UI)
            }
            return true
        }
        return super.onKeyUp(keyCode, event)
    }
}
