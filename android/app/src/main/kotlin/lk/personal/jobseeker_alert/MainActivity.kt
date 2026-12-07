package lk.personal.jobseeker_alert

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.provider.Settings
import android.os.Bundle

class MainActivity : FlutterActivity() {
    private var apkInstaller: ApkInstallBridge? = null
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        apkInstaller?.restore(savedInstanceState)
        apkInstaller?.startupCleanup()
    }
    override fun onSaveInstanceState(outState: Bundle) {
        apkInstaller?.save(outState)
        super.onSaveInstanceState(outState)
    }
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (apkInstaller?.activityResult(requestCode) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }
    override fun onDestroy() {
        apkInstaller?.close()
        super.onDestroy()
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        apkInstaller = ApkInstallBridge(this,
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "careerping/apk_installation"))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "jobseeker/settings")
            .setMethodCallHandler { call, result ->
                if (call.method == "batterySettings") {
                    try {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        result.success(null)
                    } catch (e: Exception) { result.error("settings", e.message, null) }
                } else if (call.method == "notificationSettings") {
                    try {
                        startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        result.success(null)
                    } catch (e: Exception) { result.error("settings", e.message, null) }
                } else result.notImplemented()
            }
    }
}
