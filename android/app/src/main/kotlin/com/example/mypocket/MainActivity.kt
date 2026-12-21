package com.example.mypocket

import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val requestCode = 701

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.example.mypocket/sms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasSmsPermission())
                    "requestPermission" -> {
                        if (hasSmsPermission()) result.success(true)
                        else if (permissionResult != null) result.error("busy", "Permission request pending", null)
                        else {
                            permissionResult = result
                            requestPermissions(arrayOf(Manifest.permission.READ_SMS), requestCode)
                        }
                    }
                    "readInbox" -> {
                        if (!hasSmsPermission()) {
                            result.error("permission", "SMS permission required", null)
                        } else {
                            val start = call.argument<Number>("start")?.toLong() ?: 0L
                            val end = call.argument<Number>("end")?.toLong() ?: Long.MAX_VALUE
                            Thread {
                                try {
                                    val messages = mutableListOf<Map<String, Any?>>()
                                    val projection = arrayOf("_id", "address", "body", "date")
                                    contentResolver.query(Uri.parse("content://sms/inbox"), projection,
                                        "date >= ? AND date < ?", arrayOf(start.toString(), end.toString()),
                                        "date DESC")?.use { cursor ->
                                        val id = cursor.getColumnIndexOrThrow("_id")
                                        val address = cursor.getColumnIndexOrThrow("address")
                                        val body = cursor.getColumnIndexOrThrow("body")
                                        val date = cursor.getColumnIndexOrThrow("date")
                                        while (cursor.moveToNext()) {
                                            messages.add(mapOf("id" to cursor.getString(id),
                                                "address" to cursor.getString(address),
                                                "body" to cursor.getString(body), "date" to cursor.getLong(date)))
                                        }
                                    }
                                    runOnUiThread { result.success(messages) }
                                } catch (e: Exception) {
                                    runOnUiThread { result.error("read", "Unable to read SMS inbox", null) }
                                }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasSmsPermission() =
        checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == this.requestCode) {
            permissionResult?.success(hasSmsPermission())
            permissionResult = null
        }
    }
}
