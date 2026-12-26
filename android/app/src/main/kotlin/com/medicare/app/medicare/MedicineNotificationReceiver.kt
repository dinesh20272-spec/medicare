package com.medicare.app.medicare

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import androidx.core.app.AlarmManagerCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

class MedicineNotificationReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_SHOW = "com.medicare.app.medicare.SHOW_MED_NOTIFICATION"
        const val ACTION_TAKEN = "com.medicare.app.medicare.TAKEN_MED_NOTIFICATION"
        const val ACTION_SNOOZE = "com.medicare.app.medicare.SNOOZE_MED_NOTIFICATION"

        const val EXTRA_NOTIF_ID = "notif_id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_COMPACT_BODY = "compact_body"
        const val EXTRA_BIG_BODY = "big_body"
        const val EXTRA_SUMMARY = "summary"
        const val EXTRA_PAYLOAD = "medicare_payload"
        const val EXTRA_SNOOZE_MINUTES = "snooze_minutes"
        const val EXTRA_ALARM_ENABLED = "alarm_enabled"
        const val EXTRA_SOUND_URI = "sound_uri"
        const val EXTRA_VIBRATE = "vibrate"

        private const val CHANNEL_ID = "medicare_mandatory_reminders_v3"
        private const val PREFS_PENDING_ACTIONS = "medicare_pending_notif_actions"
        private const val KEY_TAKEN_PAYLOADS = "taken_payloads"

        fun showNotificationNow(
            context: Context,
            notifId: Int,
            title: String,
            compactBody: String,
            bigBody: String,
            summary: String,
            payload: String,
            snoozeMinutes: Int,
            alarmEnabled: Boolean,
            soundUri: String?,
            vibrate: Boolean,
        ) {
            ensureChannel(context)

            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(EXTRA_PAYLOAD, payload)
            }
            val openPending = PendingIntent.getActivity(
                context,
                notifId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val takenIntent = Intent(context, MedicineNotificationReceiver::class.java).apply {
                action = ACTION_TAKEN
                putExtra(EXTRA_NOTIF_ID, notifId)
                putExtra(EXTRA_PAYLOAD, payload)
            }
            val takenPending = PendingIntent.getBroadcast(
                context,
                notifId + 100001,
                takenIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val snoozeIntent = Intent(context, MedicineNotificationReceiver::class.java).apply {
                action = ACTION_SNOOZE
                putExtra(EXTRA_NOTIF_ID, notifId)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_COMPACT_BODY, compactBody)
                putExtra(EXTRA_BIG_BODY, bigBody)
                putExtra(EXTRA_SUMMARY, summary)
                putExtra(EXTRA_PAYLOAD, payload)
                putExtra(EXTRA_SNOOZE_MINUTES, snoozeMinutes)
                putExtra(EXTRA_ALARM_ENABLED, alarmEnabled)
                putExtra(EXTRA_SOUND_URI, soundUri)
                putExtra(EXTRA_VIBRATE, vibrate)
            }
            val snoozePending = PendingIntent.getBroadcast(
                context,
                notifId + 200001,
                snoozeIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val builder = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(compactBody)
                .setSubText(summary)
                .setColor(Color.parseColor("#008F83"))
                .setStyle(
                    NotificationCompat.BigTextStyle()
                        .bigText(bigBody)
                        .setBigContentTitle(title)
                        .setSummaryText(summary),
                )
                .setPriority(NotificationCompat.PRIORITY_MAX)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setDefaults(NotificationCompat.DEFAULT_ALL)
                .setContentIntent(openPending)
                .addAction(0, "Taken", takenPending)
                .addAction(0, "Snooze", snoozePending)
                .addAction(0, "View Details", openPending)

            try {
                NotificationManagerCompat.from(context).notify(notifId, builder.build())
            } catch (_: SecurityException) {
                // POST_NOTIFICATIONS denied by user
            }
        }

        private fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        "Medicine Reminders",
                        NotificationManager.IMPORTANCE_HIGH,
                    ).apply {
                        description = "Scheduled medicine reminder notifications"
                        enableLights(true)
                        lightColor = Color.parseColor("#00BFA5")
                        enableVibration(true)
                    }
                    nm.createNotificationChannel(channel)
                }
            }
        }

        fun consumePendingTakenPayloads(context: Context): List<String> {
            val prefs = context.getSharedPreferences(PREFS_PENDING_ACTIONS, Context.MODE_PRIVATE)
            val set = prefs.getStringSet(KEY_TAKEN_PAYLOADS, emptySet()) ?: emptySet()
            if (set.isEmpty()) return emptyList()
            val list = set.toList()
            prefs.edit().remove(KEY_TAKEN_PAYLOADS).apply()
            return list
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val notifId = intent.getIntExtra(EXTRA_NOTIF_ID, 9900001)
        when (intent.action) {
            ACTION_TAKEN -> {
                NotificationManagerCompat.from(context).cancel(notifId)
                context.stopService(Intent(context, MedicineAlarmService::class.java))
                val payload = intent.getStringExtra(EXTRA_PAYLOAD)
                if (!payload.isNullOrEmpty()) {
                    val deliveredToFlutter = MainActivity.dispatchTakenPayloadIfAlive(payload)
                    if (!deliveredToFlutter) {
                        val prefs = context.getSharedPreferences(PREFS_PENDING_ACTIONS, Context.MODE_PRIVATE)
                        val existing = prefs.getStringSet(KEY_TAKEN_PAYLOADS, emptySet())?.toMutableSet()
                            ?: mutableSetOf()
                        existing.add(payload)
                        prefs.edit().putStringSet(KEY_TAKEN_PAYLOADS, existing).apply()
                    }
                }
            }
            ACTION_SNOOZE -> {
                NotificationManagerCompat.from(context).cancel(notifId)
                context.stopService(Intent(context, MedicineAlarmService::class.java))
                val snoozeMin = intent.getIntExtra(EXTRA_SNOOZE_MINUTES, 10).coerceIn(1, 60)
                val triggerAt = System.currentTimeMillis() + snoozeMin * 60_000L
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "MediCare • Snoozed Reminder"
                val compactBody = intent.getStringExtra(EXTRA_COMPACT_BODY) ?: "Time for your medicine"
                val bigBody = intent.getStringExtra(EXTRA_BIG_BODY) ?: compactBody
                val summary = intent.getStringExtra(EXTRA_SUMMARY) ?: "Snoozed"
                val payload = intent.getStringExtra(EXTRA_PAYLOAD) ?: ""
                val alarmEnabled = intent.getBooleanExtra(EXTRA_ALARM_ENABLED, false)
                val soundUri = intent.getStringExtra(EXTRA_SOUND_URI)
                val vibrate = intent.getBooleanExtra(EXTRA_VIBRATE, true)

                val snoozeNotifId = 9000000 + ((notifId and 0x7FFFF))
                MedicineNotificationScheduler.schedule(
                    context = context,
                    notifId = snoozeNotifId,
                    triggerAtMillis = triggerAt,
                    title = "$title (Snoozed)",
                    compactBody = compactBody,
                    bigBody = bigBody,
                    summary = "$summary • Snoozed ${snoozeMin}m",
                    payload = payload,
                    snoozeMinutes = snoozeMin,
                    alarmEnabled = alarmEnabled,
                    soundUri = soundUri,
                    vibrate = vibrate,
                )
                if (alarmEnabled) {
                    MedicineAlarmScheduler.schedule(
                        context = context,
                        alarmId = snoozeNotifId + 1,
                        triggerAtMillis = triggerAt,
                        title = "$title (Snoozed)",
                        body = compactBody,
                        soundUri = soundUri,
                        vibrate = vibrate,
                        snoozeMinutes = snoozeMin,
                    )
                }
            }
            else -> {
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "MediCare • Medicine Reminder"
                val compactBody = intent.getStringExtra(EXTRA_COMPACT_BODY) ?: "Time for your scheduled medicine"
                val bigBody = intent.getStringExtra(EXTRA_BIG_BODY) ?: compactBody
                val summary = intent.getStringExtra(EXTRA_SUMMARY) ?: "Medicine Reminder"
                val payload = intent.getStringExtra(EXTRA_PAYLOAD) ?: ""
                val snoozeMin = intent.getIntExtra(EXTRA_SNOOZE_MINUTES, 10)
                val alarmEnabled = intent.getBooleanExtra(EXTRA_ALARM_ENABLED, false)
                val soundUri = intent.getStringExtra(EXTRA_SOUND_URI)
                val vibrate = intent.getBooleanExtra(EXTRA_VIBRATE, true)

                showNotificationNow(
                    context = context,
                    notifId = notifId,
                    title = title,
                    compactBody = compactBody,
                    bigBody = bigBody,
                    summary = summary,
                    payload = payload,
                    snoozeMinutes = snoozeMin,
                    alarmEnabled = alarmEnabled,
                    soundUri = soundUri,
                    vibrate = vibrate,
                )
            }
        }
    }
}

object MedicineNotificationScheduler {
    private const val PREFS_NAME = "medicare_native_notifications"
    private const val KEY_IDS = "scheduled_notif_ids"

    fun schedule(
        context: Context,
        notifId: Int,
        triggerAtMillis: Long,
        title: String,
        compactBody: String,
        bigBody: String,
        summary: String,
        payload: String,
        snoozeMinutes: Int,
        alarmEnabled: Boolean,
        soundUri: String?,
        vibrate: Boolean,
    ): String {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, MedicineNotificationReceiver::class.java).apply {
            action = MedicineNotificationReceiver.ACTION_SHOW
            putExtra(MedicineNotificationReceiver.EXTRA_NOTIF_ID, notifId)
            putExtra(MedicineNotificationReceiver.EXTRA_TITLE, title)
            putExtra(MedicineNotificationReceiver.EXTRA_COMPACT_BODY, compactBody)
            putExtra(MedicineNotificationReceiver.EXTRA_BIG_BODY, bigBody)
            putExtra(MedicineNotificationReceiver.EXTRA_SUMMARY, summary)
            putExtra(MedicineNotificationReceiver.EXTRA_PAYLOAD, payload)
            putExtra(MedicineNotificationReceiver.EXTRA_SNOOZE_MINUTES, snoozeMinutes)
            putExtra(MedicineNotificationReceiver.EXTRA_ALARM_ENABLED, alarmEnabled)
            putExtra(MedicineNotificationReceiver.EXTRA_SOUND_URI, soundUri)
            putExtra(MedicineNotificationReceiver.EXTRA_VIBRATE, vibrate)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            notifId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val showIntent = PendingIntent.getActivity(
            context,
            notifId,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            alarmManager.canScheduleExactAlarms()

        val modeUsed = if (canExact) {
            try {
                AlarmManagerCompat.setAlarmClock(alarmManager, triggerAtMillis, showIntent, pendingIntent)
                "alarmClock"
            } catch (_: SecurityException) {
                AlarmManagerCompat.setAndAllowWhileIdle(
                    alarmManager,
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent,
                )
                "inexactFallback"
            }
        } else {
            AlarmManagerCompat.setAndAllowWhileIdle(
                alarmManager,
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent,
            )
            "inexact"
        }

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val ids = prefs.getStringSet(KEY_IDS, emptySet())?.toMutableSet() ?: mutableSetOf()
        ids.add(notifId.toString())
        prefs.edit().putStringSet(KEY_IDS, ids).apply()
        return modeUsed
    }

    fun cancel(context: Context, notifId: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, MedicineNotificationReceiver::class.java).apply {
            action = MedicineNotificationReceiver.ACTION_SHOW
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            notifId,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )
        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
        NotificationManagerCompat.from(context).cancel(notifId)
    }

    fun cancelAll(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val ids = prefs.getStringSet(KEY_IDS, emptySet()) ?: emptySet()
        for (raw in ids) {
            raw.toIntOrNull()?.let { cancel(context, it) }
        }
        prefs.edit().remove(KEY_IDS).apply()
        return ids.size
    }

    fun count(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getStringSet(KEY_IDS, emptySet())?.size ?: 0
    }
}
