package com.sunurjasolar.sunurja_solar

import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.sunurjasolar.sunurja_solar/share"
    private val updateChannelName = "com.sunurjasolar.sunurja_solar/app_update"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledShareTargets" -> {
                        result.success(
                            mapOf(
                                "whatsapp" to canSharePdfToPackage("com.whatsapp"),
                                "whatsappBusiness" to canSharePdfToPackage("com.whatsapp.w4b")
                            )
                        )
                    }

                    "sharePdf" -> {
                        val filePath = call.argument<String>("filePath")
                        val message = call.argument<String>("message") ?: ""
                        val packageName = call.argument<String>("packageName")
                        val chooserTitle = call.argument<String>("chooserTitle") ?: "Share PDF"

                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "filePath is required", null)
                            return@setMethodCallHandler
                        }

                        val sourceFile = File(filePath)
                        if (!sourceFile.exists()) {
                            result.error("FILE_NOT_FOUND", "PDF file does not exist: $filePath", null)
                            return@setMethodCallHandler
                        }

                        try {
                            // Copy to cacheDir/shared_pdfs so FileProvider <cache-path>
                            // always resolves cleanly regardless of source directory.
                            val sharedDir = File(cacheDir, "shared_pdfs").apply { mkdirs() }
                            val shareFile = File(sharedDir, sourceFile.name)
                            if (sourceFile.canonicalPath != shareFile.canonicalPath) {
                                sourceFile.copyTo(shareFile, overwrite = true)
                            }

                            val authority = "${applicationContext.packageName}.fileprovider"
                            val uri = FileProvider.getUriForFile(this, authority, shareFile)

                            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "application/pdf"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_SUBJECT, chooserTitle)
                                if (message.isNotBlank()) {
                                    putExtra(Intent.EXTRA_TEXT, message)
                                }
                                clipData = ClipData.newUri(contentResolver, shareFile.name, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }

                            if (!packageName.isNullOrBlank()) {
                                val targetedIntent = Intent(sendIntent).setPackage(packageName)
                                if (targetedIntent.resolveActivity(packageManager) != null) {
                                    try {
                                        grantUriPermission(
                                            packageName,
                                            uri,
                                            Intent.FLAG_GRANT_READ_URI_PERMISSION
                                        )
                                        startActivity(targetedIntent)
                                        result.success(true)
                                        return@setMethodCallHandler
                                    } catch (_: Exception) {
                                        // Fall through to Android system share chooser
                                    }
                                }
                            }

                            val chooser = Intent.createChooser(sendIntent, chooserTitle).apply {
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(chooser)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message ?: "Unable to share PDF", null)
                        }
                    }

                    "shareText" -> {
                        val message = call.argument<String>("message") ?: ""
                        val packageName = call.argument<String>("packageName")
                        val chooserTitle = call.argument<String>("chooserTitle") ?: "Share Message"

                        if (message.isBlank()) {
                            result.error("INVALID_ARGS", "message is required", null)
                            return@setMethodCallHandler
                        }

                        try {
                            val textIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, message)
                            }
                            if (!packageName.isNullOrBlank()) {
                                val targeted = Intent(textIntent).setPackage(packageName)
                                if (targeted.resolveActivity(packageManager) != null) {
                                    try {
                                        startActivity(targeted)
                                        result.success(true)
                                        return@setMethodCallHandler
                                    } catch (_: Exception) {
                                        // Fall through to chooser
                                    }
                                }
                            }
                            startActivity(Intent.createChooser(textIntent, chooserTitle))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message ?: "Unable to share message", null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updateChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "filePath is required", null)
                            return@setMethodCallHandler
                        }

                        val sourceFile = File(filePath)
                        if (!sourceFile.exists()) {
                            result.error("FILE_NOT_FOUND", "APK file not found: $filePath", null)
                            return@setMethodCallHandler
                        }

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            try {
                                val settingsIntent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:${applicationContext.packageName}")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(settingsIntent)
                                result.success("PERMISSION_REQUIRED")
                            } catch (e: Exception) {
                                result.error(
                                    "PERMISSION_SETTINGS_FAILED",
                                    e.message ?: "Unable to open install permission settings.",
                                    null
                                )
                            }
                            return@setMethodCallHandler
                        }

                        try {
                            val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
                            val installFile = File(updatesDir, sourceFile.name)
                            if (sourceFile.canonicalPath != installFile.canonicalPath) {
                                sourceFile.copyTo(installFile, overwrite = true)
                            }

                            val authority = "${applicationContext.packageName}.fileprovider"
                            val uri = FileProvider.getUriForFile(this, authority, installFile)

                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(installIntent)
                            result.success("INSTALLER_OPENED")
                        } catch (e: Exception) {
                            result.error("INSTALL_FAILED", e.message ?: "Unable to launch APK installer.", null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun canSharePdfToPackage(packageName: String): Boolean {
        return try {
            val probeIntent = Intent(Intent.ACTION_SEND).apply {
                type = "application/pdf"
                setPackage(packageName)
            }
            if (probeIntent.resolveActivity(packageManager) != null) {
                true
            } else {
                packageManager.getPackageInfo(packageName, 0)
                true
            }
        } catch (_: Exception) {
            false
        }
    }
}
