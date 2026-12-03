package com.bookmypooja.bmp_app

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build

/**
 * Creates the push channel when the process starts, which includes FCM
 * waking a killed app to deliver a message, so the channel exists before the
 * first notification is posted.
 *
 * bmp_scripts (services/events/fcm_push.py) sends every push on
 * [UPDATES_CHANNEL_ID]. If the channel doesn't exist Android puts the message
 * in the low-priority "Miscellaneous" fallback channel: it goes to the tray
 * but never pops up as a heads-up banner over other apps.
 */
class BmpApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        createNotificationChannels()
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            UPDATES_CHANNEL_ID,
            "Booking updates",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Booking confirmations, pandit assignment and other order updates"
            enableVibration(true)
            enableLights(true)
            setShowBadge(true)
            setSound(
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
        }
        manager.createNotificationChannel(channel)
    }

    companion object {
        const val UPDATES_CHANNEL_ID = "bmp_updates"
    }
}
