package com.medicare.app.medicare

import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private var activeChannel: MethodChannel? = null
        private val mainThreadHandler = Handler(Looper.getMainLooper())

        fun dispatchTakenPayloadIfAlive(payload: String): Boolean {
            val ch = activeChannel ?: return false
            mainThreadHandler.post {
                ch.invokeMethod("onNotificationTaken", payload)
            }
            return true
        }
    }

    private val channelName = "com.medicare.app.medicare/alarm"
    private var mediaPlayer: MediaPlayer? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var previewStopRunnable: Runnable? = null
    private var pendingLaunchPayload: String? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = intent.getStringExtra(MedicineNotificationReceiver.EXTRA_PAYLOAD)
        if (!payload.isNullOrEmpty()) {
            val ch = activeChannel
            if (ch != null) {
                ch.invokeMethod("onNotificationOpened", payload)
            } else {
                pendingLaunchPayload = payload
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val payloadFromLaunch = intent?.getStringExtra(MedicineNotificationReceiver.EXTRA_PAYLOAD)
        if (!payloadFromLaunch.isNullOrEmpty()) {
            pendingLaunchPayload = payloadFromLaunch
        }
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        activeChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "listAlarmSounds" -> {
                    result.success(listAvailableAlarmSounds())
                }
                "getDefaultAlarmUri" -> {
                    val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                    result.success(uri?.toString() ?: "")
                }
                "hasExactAlarmPermission" -> {
                    val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                    val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                        am.canScheduleExactAlarms()
                    result.success(canExact)
                }
                "consumeInitialNotificationPayload" -> {
                    val p = pendingLaunchPayload
                    pendingLaunchPayload = null
                    result.success(p)
                }
                "consumePendingTakenPayloads" -> {
                    result.success(MedicineNotificationReceiver.consumePendingTakenPayloads(this))
                }
                "showNativeNotificationNow" -> {
                    val notifId = call.argument<Int>("notifId") ?: 9900001
                    val title = call.argument<String>("title") ?: "MediCare • Medicine Reminder"
                    val compactBody = call.argument<String>("compactBody") ?: "Time for your medicine"
                    val bigBody = call.argument<String>("bigBody") ?: compactBody
                    val summary = call.argument<String>("summary") ?: "Medicine Reminder"
                    val payload = call.argument<String>("payload") ?: ""
                    val snoozeMinutes = call.argument<Int>("snoozeMinutes") ?: 10
                    val alarmEnabled = call.argument<Boolean>("alarmEnabled") ?: false
                    val soundUri = call.argument<String>("soundUri")
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    MedicineNotificationReceiver.showNotificationNow(
                        context = this,
                        notifId = notifId,
                        title = title,
                        compactBody = compactBody,
                        bigBody = bigBody,
                        summary = summary,
                        payload = payload,
                        snoozeMinutes = snoozeMinutes,
                        alarmEnabled = alarmEnabled,
                        soundUri = soundUri,
                        vibrate = vibrate,
                    )
                    result.success(true)
                }
                "scheduleNativeNotification" -> {
                    val notifId = call.argument<Int>("notifId") ?: 9900001
                    val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong()
                        ?: (System.currentTimeMillis() + 10_000L)
                    val title = call.argument<String>("title") ?: "MediCare • Medicine Reminder"
                    val compactBody = call.argument<String>("compactBody") ?: "Time for your medicine"
                    val bigBody = call.argument<String>("bigBody") ?: compactBody
                    val summary = call.argument<String>("summary") ?: "Medicine Reminder"
                    val payload = call.argument<String>("payload") ?: ""
                    val snoozeMinutes = call.argument<Int>("snoozeMinutes") ?: 10
                    val alarmEnabled = call.argument<Boolean>("alarmEnabled") ?: false
                    val soundUri = call.argument<String>("soundUri")
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    val mode = MedicineNotificationScheduler.schedule(
                        context = this,
                        notifId = notifId,
                        triggerAtMillis = triggerAtMillis,
                        title = title,
                        compactBody = compactBody,
                        bigBody = bigBody,
                        summary = summary,
                        payload = payload,
                        snoozeMinutes = snoozeMinutes,
                        alarmEnabled = alarmEnabled,
                        soundUri = soundUri,
                        vibrate = vibrate,
                    )
                    result.success(mode)
                }
                "cancelAllNativeNotifications" -> {
                    val cleared = MedicineNotificationScheduler.cancelAll(this)
                    result.success(cleared)
                }
                "getNativeNotificationCount" -> {
                    result.success(MedicineNotificationScheduler.count(this))
                }
                "scheduleNativeAlarm" -> {
                    val alarmId = call.argument<Int>("alarmId") ?: 9800002
                    val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong()
                        ?: (System.currentTimeMillis() + 10_000L)
                    val title = call.argument<String>("title") ?: "MediCare Alarm"
                    val body = call.argument<String>("body") ?: "Time for your medicine"
                    val soundUri = call.argument<String>("soundUri")
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    val snoozeMinutes = call.argument<Int>("snoozeMinutes") ?: 10
                    val mode = MedicineAlarmScheduler.schedule(
                        context = this,
                        alarmId = alarmId,
                        triggerAtMillis = triggerAtMillis,
                        title = title,
                        body = body,
                        soundUri = soundUri,
                        vibrate = vibrate,
                        snoozeMinutes = snoozeMinutes,
                    )
                    result.success(mode)
                }
                "cancelNativeAlarm" -> {
                    val alarmId = call.argument<Int>("alarmId") ?: 0
                    if (alarmId != 0) {
                        MedicineAlarmScheduler.cancel(this, alarmId)
                    }
                    result.success(true)
                }
                "cancelAllNativeAlarms" -> {
                    MedicineAlarmScheduler.cancelAll(this)
                    stopAlarmAudio()
                    stopService(Intent(this, MedicineAlarmService::class.java))
                    result.success(true)
                }
                "previewAlarmSound" -> {
                    val uriStr = call.argument<String>("uri")
                    playAlarmAudio(uriStr, looping = false, vibrate = false)
                    previewStopRunnable?.let { mainHandler.removeCallbacks(it) }
                    val stopTask = Runnable { stopAlarmAudio() }
                    previewStopRunnable = stopTask
                    mainHandler.postDelayed(stopTask, 2800)
                    result.success(true)
                }
                "startAlarmPlayback" -> {
                    val uriStr = call.argument<String>("uri")
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    playAlarmAudio(uriStr, looping = true, vibrate = vibrate)
                    result.success(true)
                }
                "stopAlarmPlayback" -> {
                    stopAlarmAudio()
                    stopService(Intent(this, MedicineAlarmService::class.java))
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun listAvailableAlarmSounds(): List<Map<String, String>> {
        val list = mutableListOf<Map<String, String>>()
        val defaultAlarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        list.add(
            mapOf(
                "id" to "default_alarm",
                "title" to "Default System Alarm",
                "uri" to (defaultAlarmUri?.toString() ?: "")
            )
        )

        val defaultNotifUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        if (defaultNotifUri != null) {
            list.add(
                mapOf(
                    "id" to "gentle_chime",
                    "title" to "Gentle Notification Tone",
                    "uri" to defaultNotifUri.toString()
                )
            )
        }

        try {
            val manager = RingtoneManager(this)
            manager.setType(RingtoneManager.TYPE_ALARM)
            val cursor = manager.cursor
            var count = 0
            while (cursor != null && cursor.moveToNext() && count < 12) {
                val title = cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX) ?: "Alarm Tone"
                val uri = manager.getRingtoneUri(cursor.position)?.toString() ?: continue
                if (list.none { it["uri"] == uri }) {
                    list.add(
                        mapOf(
                            "id" to "alarm_$count",
                            "title" to title,
                            "uri" to uri
                        )
                    )
                    count++
                }
            }
        } catch (_: Exception) {
            // Fallback gracefully to system defaults on restricted devices.
        }
        return list
    }

    private fun playAlarmAudio(uriStr: String?, looping: Boolean, vibrate: Boolean) {
        stopAlarmAudio()
        try {
            val targetUri = if (!uriStr.isNullOrEmpty()) {
                Uri.parse(uriStr)
            } else {
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            }
            if (targetUri != null) {
                val player = MediaPlayer()
                player.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                player.setDataSource(this, targetUri)
                player.isLooping = looping
                player.prepare()
                player.start()
                mediaPlayer = player
            }
        } catch (_: Exception) {
            // Ignore playback failure cleanly if device restricts audio focus.
        }

        if (vibrate) {
            startVibration()
        }
    }

    @Suppress("DEPRECATION")
    private fun startVibration() {
        try {
            val pattern = longArrayOf(0, 500, 400, 500)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator?.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator?.vibrate(VibrationEffect.createWaveform(pattern, 0))
                } else {
                    vibrator?.vibrate(pattern, 0)
                }
            }
        } catch (_: Exception) {}
    }

    @Suppress("DEPRECATION")
    private fun stopAlarmAudio() {
        previewStopRunnable?.let { mainHandler.removeCallbacks(it) }
        previewStopRunnable = null
        try {
            mediaPlayer?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (_: Exception) {}
        mediaPlayer = null

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator?.cancel()
            } else {
                val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                vibrator?.cancel()
            }
        } catch (_: Exception) {}
    }

    override fun onDestroy() {
        stopAlarmAudio()
        super.onDestroy()
    }
}
