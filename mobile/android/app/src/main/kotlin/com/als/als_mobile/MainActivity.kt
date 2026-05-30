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

    private val longPressRunnable = Runnable {
        if (isVolumeDownHeld && !isRecording) {
            longPressTriggered = true
            isRecording = true
            methodChannel?.invokeMethod("onVoiceCommandActivated", null)
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) {
            if (isRecording) {
                // Nếu đang ghi âm mà bấm phím -> Chặn luôn để chuẩn bị tắt ở onKeyUp
                return true
            }

            if (!isVolumeDownHeld) {
                isVolumeDownHeld = true
                longPressTriggered = false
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

            if (isRecording && !longPressTriggered) {
                // Đang ghi âm và người dùng bấm nhả phím 1 lần nữa -> Kết thúc ghi âm
                isRecording = false
                methodChannel?.invokeMethod("onVoiceCommandDeactivated", null)
            } else if (longPressTriggered) {
                // Vừa mới kích hoạt long press xong, người dùng thả tay ra -> Bỏ qua, tiếp tục ghi âm
                longPressTriggered = false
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
