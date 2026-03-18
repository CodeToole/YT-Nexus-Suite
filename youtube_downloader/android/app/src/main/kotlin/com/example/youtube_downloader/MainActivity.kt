package com.example.youtube_downloader

import android.content.ContentValues
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.youtube_downloader/ringtone"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "setRingtone") {
                val filePath = call.argument<String>("filePath")
                if (filePath != null) {
                    val success = setRingtone(filePath)
                    if (success) {
                        result.success("Ringtone set successfully")
                    } else {
                        result.error("UNAVAILABLE", "Failed to set ringtone. You may need to grant permission.", null)
                    }
                } else {
                    result.error("INVALID_ARGUMENT", "File path is null", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun setRingtone(filePath: String): Boolean {
        val context = applicationContext
        
        // 1. Check for permission to write settings
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            if (!Settings.System.canWrite(context)) {
                val intent = Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS)
                intent.data = Uri.parse("package:" + context.packageName)
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(intent)
                return false // We asked for permission, return false for now
            }
        }

        val file = File(filePath)
        if (!file.exists()) return false

        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DATA, file.absolutePath)
            put(MediaStore.MediaColumns.TITLE, file.nameWithoutExtension)
            put(MediaStore.MediaColumns.MIME_TYPE, "audio/mp3")
            put(MediaStore.MediaColumns.SIZE, file.length())
            put(MediaStore.Audio.Media.IS_RINGTONE, true)
            put(MediaStore.Audio.Media.IS_NOTIFICATION, false)
            put(MediaStore.Audio.Media.IS_ALARM, false)
            put(MediaStore.Audio.Media.IS_MUSIC, false)
        }

        // Insert into MediaStore to get a content URI
        val uri = MediaStore.Audio.Media.getContentUriForPath(file.absolutePath)
        
        // delete old entry if exists (by data path) to avoid duplicates
        context.contentResolver.delete(uri!!, MediaStore.MediaColumns.DATA + "=\"" + file.absolutePath + "\"", null)
        
        val newUri = context.contentResolver.insert(uri, values)

        if (newUri != null) {
            try {
                RingtoneManager.setActualDefaultRingtoneUri(context, RingtoneManager.TYPE_RINGTONE, newUri)
                return true
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }
        return false
    }
}
