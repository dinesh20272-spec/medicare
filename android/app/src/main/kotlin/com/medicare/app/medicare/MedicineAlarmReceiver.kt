package com.medicare.app.medicare

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.AlarmManagerCompat
import androidx.core.content.ContextCompat

class MedicineAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        when (action) {
            MedicineAlarmService.ACTION_STOP -> {
                val stopIntent = Intent(context, MedicineAlarmService::class.java).apply {
                    this.action = MedicineAlarmService.ACTION_STOP
                }
                context.startService(stopIntent)
            }
            MedicineAlarmService.ACTION_SNOOZE -> {
                val snoozeIntent = Intent(context, MedicineAlarmService::class.java).apply {
                    this.action = MedicineAlarmService.ACTION_SNOOZE
                    putExtras(intent)
                }
                ContextCompat.startForegroundService(context, snoozeIntent)
            }
            else -> {
                val serviceIntent = Intent(context, MedicineAlarmService::class.java).apply {
                    this.action = MedicineAlarmService.ACTION_START
                    putExtras(intent)
                }
                ContextCompat.startForegroundService(context, serviceIntent)
            }
        }
    }
}

object MedicineAlarmScheduler {
    private const val PREFS_NAME = "medicare_native_alarms"
    private const val KEY_IDS = "scheduled_ids"

    fun schedule(
        context: Context,
        alarmId: Int,
        triggerAtMillis: Long,
        title: String,
        body: String,
        soundUri: String?,
        vibrate: Boolean,
        snoozeMinutes: Int,
    ): String {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, MedicineAlarmReceiver::class.java).apply {
            action = MedicineAlarmService.ACTION_START
            putExtra(MedicineAlarmService.EXTRA_ALARM_ID, alarmId)
            putExtra(MedicineAlarmService.EXTRA_TITLE, title)
            putExtra(MedicineAlarmService.EXTRA_BODY, body)
            putExtra(MedicineAlarmService.EXTRA_SOUND_URI, soundUri)
            putExtra(MedicineAlarmService.EXTRA_VIBRATE, vibrate)
            putExtra(MedicineAlarmService.EXTRA_SNOOZE_MINUTES, snoozeMinutes)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            alarmId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val showIntent = PendingIntent.getActivity(
            context,
            alarmId,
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
        ids.add(alarmId.toString())
        prefs.edit().putStringSet(KEY_IDS, ids).apply()
        return modeUsed
    }

    fun cancel(context: Context, alarmId: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, MedicineAlarmReceiver::class.java).apply {
            action = MedicineAlarmService.ACTION_START
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            alarmId,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )
        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
    }

    fun cancelAll(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val ids = prefs.getStringSet(KEY_IDS, emptySet()) ?: emptySet()
        for (raw in ids) {
            raw.toIntOrNull()?.let { cancel(context, it) }
        }
        prefs.edit().remove(KEY_IDS).apply()
    }
}
