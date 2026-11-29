package app.norigo.norigo_app

import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.norigo/map").setMethodCallHandler { call, result ->
            if (call.method != "tileHeaders") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                @Suppress("DEPRECATION")
                val cert = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                        .signingInfo?.apkContentsSigners?.firstOrNull()
                } else {
                    packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
                        .signatures?.firstOrNull()
                }
                if (cert == null) {
                    result.error("missing_signer", "No app signing certificate", null)
                } else {
                    val sha1 = MessageDigest.getInstance("SHA-1").digest(cert.toByteArray())
                        .joinToString(":") { "%02X".format(it) }
                    result.success(mapOf("X-Android-Package" to packageName, "X-Android-Cert" to sha1))
                }
            } catch (error: PackageManager.NameNotFoundException) {
                result.error("missing_package", "App signing information unavailable", null)
            }
        }
    }
}
