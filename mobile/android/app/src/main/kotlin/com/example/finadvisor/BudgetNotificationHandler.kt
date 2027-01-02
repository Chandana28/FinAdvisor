package com.example.finadvisor

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class BudgetNotificationHandler(
    private val activity: MainActivity,
) : MethodChannel.MethodCallHandler {
    private var permissionResult: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestPermission" -> requestPermission(result)
            "showOverBudgetAlert" -> showOverBudgetAlert(result)
            else -> result.notImplemented()
        }
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        if (permissionResult != null) {
            result.error("permission_request_pending", "A request is already in progress.", null)
            return
        }
        permissionResult = result
        activity.requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE,
        )
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQUEST_CODE) return
        permissionResult?.success(
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED,
        )
        permissionResult = null
    }

    private fun showOverBudgetAlert(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(false)
            return
        }
        try {
            val manager =
                activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID,
                        "Budget alerts",
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ).apply {
                        description = "Generic local reminders to review a category budget."
                    },
                )
            }
            val intent = Intent(activity, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                activity,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(activity, CHANNEL_ID)
            } else {
                Notification.Builder(activity)
            }
            manager.notify(
                NOTIFICATION_ID,
                builder
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle("Budget update")
                    .setContentText(
                        "A category budget has been exceeded. Open TrueNorthSpend to review.",
                    )
                    .setContentIntent(pendingIntent)
                    .setAutoCancel(true)
                    .build(),
            )
            result.success(true)
        } catch (_: SecurityException) {
            result.error(
                "notifications_unavailable",
                "Notification permission is unavailable.",
                null,
            )
        }
    }

    companion object {
        private const val REQUEST_CODE = 4108
        private const val NOTIFICATION_ID = 4108
        private const val CHANNEL_ID = "truenorthspend_budget_alerts"
    }
}
