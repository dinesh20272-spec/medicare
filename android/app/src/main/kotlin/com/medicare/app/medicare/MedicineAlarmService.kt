package com.medicare.app.medicare

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat

class MedicineAlarmService : Service() {
    companion object {
        const val ACTION_START = "com.medicare.app.medicare.ALARM_START"
        const val ACTION_STOP = "com.medicare.app.medicare.ALARM_STOP"
        const val ACTION_SNOOZE = "com.medicare.app.medicare.ALARM_SNOOZE"

        const val EXTRA_ALARM_ID = "alarm_id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_SOUND_URI = "sound_uri"
        const val EXTRA_VIBRATE = "vibrate"
        const val EXTRA_SNOOZE_MINUTES = "snooze_minutes"

        private const val FG_CHANNEL_ID = "medicare_active_alarm_fg"
        private const val FG_NOTIFICATION_ID = 9800001
    }

    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopPlaybackAndSelf()
                return START_NOT_STICKY
            }
            ACTION_SNOOZE -> {
                val alarmId = intent.getIntExtra(EXTRA_ALARM_ID, 9800002)
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "MediCare Alarm"
                val body = intent.getStringExtra(EXTRA_BODY) ?: "Time for your medicine"
                val soundUri = intent.getStringExtra(EXTRA_SOUND_URI)
                val vibrate = intent.getBooleanExtra(EXTRA_VIBRATE, true)
                val snoozeMin = intent.getIntExtra(EXTRA_SNOOZE_MINUTES, 10).coerceIn(1, 60)

                val snoozeAt = System.currentTimeMillis() + snoozeMin * 60_000L
                MedicineAlarmScheduler.schedule(
                    context = this,
                    alarmId = alarmId,
                    triggerAtMillis = snoozeAt,
                    title = "$title (Snoozed)",
                    body = body,
                    soundUri = soundUri,
                    vibrate = vibrate,
                    snoozeMinutes = snoozeMin,
                )
                stopPlaybackAndSelf()
                return START_NOT_STICKY
            }
            else -> {
                val alarmId = intent?.getIntExtra(EXTRA_ALARM_ID, 9800002) ?: 9800002
                val title = intent?.getStringExtra(EXTRA_TITLE) ?: "MediCare Alarm"
                val body = intent?.getStringExtra(EXTRA_BODY) ?: "Time for your scheduled medicine"
                val soundUri = intent?.getStringExtra(EXTRA_SOUND_URI)
                val vibrate = intent?.getBooleanExtra(EXTRA_VIBRATE, true) ?: true
                val snoozeMin = intent?.getIntExtra(EXTRA_SNOOZE_MINUTES, 10) ?: 10

                startForeground(
                    FG_NOTIFICATION_ID,
                    buildForegroundNotification(alarmId, title, body, soundUri, vibrate, snoozeMin),
                )
                acquireWakeLock()
                startAlarmAudio(soundUri, vibrate)
                return START_STICKY
            }
        }
    }

    private fun ensureForegroundChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = nm.getNotificationChannel(FG_CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    FG_CHANNEL_ID,
                    "Active Medicine Alarm",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Ringing medicine alarm controls"
                    setSound(null, null) // MediaPlayer plays USAGE_ALARM audio directly
                    enableVibration(false)
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    private fun buildForegroundNotification(
        alarmId: Int,
        title: String,
        body: String,
        soundUri: String?,
        vibrate: Boolean,
        snoozeMinutes: Int,
    ): Notification {
        ensureForegroundChannel()

        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            alarmId,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val stopIntent = Intent(this, MedicineAlarmReceiver::class.java).apply {
            action = ACTION_STOP
        }
        val stopPending = PendingIntent.getBroadcast(
            this,
            alarmId + 1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val snoozeIntent = Intent(this, MedicineAlarmReceiver::class.java).apply {
            action = ACTION_SNOOZE
            putExtra(EXTRA_ALARM_ID, alarmId)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_SOUND_URI, soundUri)
            putExtra(EXTRA_VIBRATE, vibrate)
            putExtra(EXTRA_SNOOZE_MINUTES, snoozeMinutes)
        }
        val snoozePending = PendingIntent.getBroadcast(
            this,
            alarmId + 2,
            snoozeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(this, FG_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(openPending)
            .setFullScreenIntent(openPending, true)
            .addAction(0, "STOP ALARM", stopPending)
            .addAction(0, "SNOOZE ${snoozeMinutes}m", snoozePending)
            .build()
    }

    private fun acquireWakeLock() {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            wakeLock?.let { if (it.isHeld) it.release() }
            wakeLock = pm?.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "medicare:alarm_wakelock",
            )?.apply {
                acquire(5 * 60 * 1000L)
            }
        } catch (_: Exception) {}
    }

    private fun startAlarmAudio(uriStr: String?, vibrate: Boolean) {
        stopAudioAndVibration()
        val candidates = listOfNotNull(
            uriStr?.takeIf { it.isNotEmpty() }?.let { Uri.parse(it) },
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM),
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
        )

        for (uri in candidates) {
            try {
                val player = MediaPlayer()
                player.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                player.setDataSource(this, uri)
                player.isLooping = true
                player.prepare()
                player.start()
                mediaPlayer = player
                break
            } catch (_: Exception) {
                // Try next fallback URI
            }
        }

        if (vibrate) {
            startVibration()
        }
    }

    @Suppress("DEPRECATION")
    private fun startVibration() {
        try {
            val pattern = longArrayOf(0, 600, 400, 600)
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
    private fun stopAudioAndVibration() {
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

    private fun stopPlaybackAndSelf() {
        stopAudioAndVibration()
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {}
        wakeLock = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopAudioAndVibration()
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {}
        super.onDestroy()
    }
}
