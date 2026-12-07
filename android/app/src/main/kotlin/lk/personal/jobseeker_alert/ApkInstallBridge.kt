package lk.personal.jobseeker_alert

import android.app.Activity
import android.content.ClipData
import android.content.ComponentName
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/** No path is accepted after prepare: subsequent calls use an opaque ticket. */
internal class ApkInstallBridge(private val activity: Activity, private val channel: MethodChannel) {
    companion object {
        const val SETTINGS_REQUEST = 6714
        const val INSTALL_REQUEST = 6715
        private val diskGuard = Any()
        private val handoffs = InstallHandoffGate()
    }
    private data class Ticket(val token: String, val file: File, val target: InstallTarget,
        val historicalPin: Boolean, @Volatile var phase: String = "prepared")
    private val executor = Executors.newSingleThreadExecutor()
    private val busy = AtomicBoolean(false)
    private val inspector = AndroidApkInspector(activity)
    private val root get() = File(activity.filesDir, "apk-installation")
    @Volatile private var ticket: Ticket? = null

    init {
        channel.setMethodCallHandler(::handle)
    }
    fun startupCleanup() {
        executor.execute { synchronized(diskGuard) { try { cleanupObsolete() } catch (_: Exception) {} } }
    }
    private fun reject(result: MethodChannel.Result, error: Exception) {
        result.error((error as? InstallRejected)?.reason ?: "storage", "APK installation request rejected.", null)
    }
    private fun usableActivity() {
        if (activity.isFinishing || activity.isDestroyed) throw InstallRejected("installerUnavailable")
    }
    private fun systemActivity(intent: Intent): Intent {
        val resolved = activity.packageManager.queryIntentActivities(intent,
            PackageManager.MATCH_DEFAULT_ONLY or PackageManager.MATCH_SYSTEM_ONLY)
            .mapNotNull { it.activityInfo }.firstOrNull { info ->
                info.exported && info.applicationInfo.flags and
                    (ApplicationInfo.FLAG_SYSTEM or ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0
            } ?: throw InstallRejected("installerUnavailable")
        intent.component = ComponentName(resolved.packageName, resolved.name)
        return intent
    }
    private fun current(call: MethodCall): Ticket {
        val selected = ticket ?: throw InstallRejected("stale")
        if (call.argument<String>("token") != selected.token) throw InstallRejected("stale")
        return selected
    }
    private fun validate(selected: Ticket) {
        val file = ApkInstallPolicy.approvedFile(root, selected.file.path)
        ApkInstallPolicy.checksum(file, selected.target)
        ApkInstallPolicy.identity(inspector.archive(file), inspector.installed(), selected.target, Build.VERSION.SDK_INT)
    }
    private fun work(result: MethodChannel.Result, action: () -> Any?) {
        if (!busy.compareAndSet(false, true)) { reject(result, InstallRejected("busy")); return }
        executor.execute {
            try {
                val value = synchronized(diskGuard) { action() }
                activity.runOnUiThread { busy.set(false); result.success(value) }
            } catch (error: Exception) {
                activity.runOnUiThread { busy.set(false); reject(result, error) }
            }
        }
    }
    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "canInstall" -> result.success(activity.packageManager.canRequestPackageInstalls())
                "prepare" -> work(result) { prepare(call) }
                "validate" -> work(result) { validate(current(call)); null }
                "openSettings" -> {
                    val selected = current(call)
                    if (busy.get() || selected.phase != "prepared") throw InstallRejected("busy")
                    usableActivity()
                    var reserved = false
                    handoffs.exclusive { try {
                        reserved = handoffs.reserve(selected.token, selected.file.path)
                        if (!reserved) throw InstallRejected("busy")
                        val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:${activity.packageName}"))
                        selected.phase = "settings"
                        activity.startActivityForResult(systemActivity(intent), SETTINGS_REQUEST)
                    } catch (_: Exception) {
                        if (reserved) handoffs.release(selected.token)
                        selected.phase = "prepared"; throw InstallRejected("settingsUnavailable")
                    } }
                    result.success(null)
                }
                "launch" -> launch(current(call), result)
                "status" -> result.success(mapOf("phase" to current(call).phase))
                "abandon" -> work(result) {
                    val selected = current(call)
                    if (selected.phase == "settings" || selected.phase == "launched") false
                    else { deleteIfUnshared(selected); ticket = null; true }
                }
                else -> result.notImplemented()
            }
        } catch (error: Exception) { reject(result, error) }
    }
    private fun prepare(call: MethodCall): String {
        if (handoffs.active() || ticket?.phase in setOf("settings", "launched")) throw InstallRejected("busy")
        val target = InstallTarget(call.argument<Number>("build")?.toLong() ?: 0,
            call.argument<String>("sha256") ?: "", call.argument<Number>("bytes")?.toLong() ?: 0)
        ApkInstallPolicy.validateTarget(target)
        val source = ApkInstallPolicy.approvedFile(File(activity.cacheDir, "careerping-apk"),
            call.argument<String>("path") ?: "")
        // Accept only the completed filename generated by the download store.
        if (source.name != "payload.apk" || !source.parentFile.name.startsWith("attempt-")) throw InstallRejected("pathRejected")
        ApkInstallPolicy.checksum(source, target)
        ApkInstallPolicy.identity(inspector.archive(source), inspector.installed(), target, Build.VERSION.SDK_INT)
        root.mkdirs()
        cleanupObsolete()
        val destination = File(root, "${target.build}-${target.sha256}.apk")
        if (!destination.exists()) {
            val existingBytes = root.listFiles()?.filter { it.extension == "apk" }?.sumOf { it.length() } ?: 0
            if (existingBytes + target.bytes > 2 * ApkInstallPolicy.MAX_BYTES) throw InstallRejected("storage")
            val part = File(root, "${UUID.randomUUID()}.part")
            try {
                source.inputStream().use { input -> part.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var count = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        count += read
                        if (count > target.bytes || count > ApkInstallPolicy.MAX_BYTES) throw InstallRejected("integrity")
                        output.write(buffer, 0, read)
                    }
                    output.fd.sync()
                } }
                ApkInstallPolicy.checksum(part, target)
                if (!part.renameTo(destination)) throw InstallRejected("storage")
                if (!destination.setReadOnly()) throw InstallRejected("storage")
            } finally { part.delete() }
        }
        val selected = Ticket(UUID.randomUUID().toString(), destination, target, pin(destination).exists())
        validate(selected) // Revalidate an existing snapshot before reuse too.
        ticket = selected
        return selected.token
    }
    private fun launch(selected: Ticket, result: MethodChannel.Result) {
        if (selected.phase != "prepared" || !busy.compareAndSet(false, true)) throw InstallRejected("busy")
        executor.execute {
            try {
                synchronized(diskGuard) { validate(selected) }
                val stamp = selected.file.lastModified()
                activity.runOnUiThread {
                    if (activity.isFinishing || activity.isDestroyed) {
                        busy.set(false); reject(result, InstallRejected("installerUnavailable"))
                        return@runOnUiThread
                    }
                    // Ask Flutter for CURRENT eligibility after expensive native
                    // validation, immediately before granting/launching the URI.
                    channel.invokeMethod("confirmLaunch", selected.token, object : MethodChannel.Result {
                        override fun success(value: Any?) {
                            var reserved = false
                            handoffs.exclusive { try {
                                reserved = handoffs.reserve(selected.token, selected.file.path)
                                if (!reserved) throw InstallRejected("busy")
                                if (value != true || ticket !== selected) throw InstallRejected("stale")
                                usableActivity()
                                if (!activity.packageManager.canRequestPackageInstalls()) throw InstallRejected("permissionDenied")
                                if (!selected.file.isFile || selected.file.length() != selected.target.bytes ||
                                    selected.file.lastModified() != stamp) throw InstallRejected("integrity")
                                if (inspector.installed().build >= selected.target.build) throw InstallRejected("downgrade")
                                val uri = FileProvider.getUriForFile(activity,
                                    "${activity.packageName}.apkprovider", selected.file)
                                @Suppress("DEPRECATION")
                                val intent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                                    setDataAndType(uri, "application/vnd.android.package-archive")
                                    clipData = ClipData.newRawUri("CareerPing update", uri)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    putExtra(Intent.EXTRA_RETURN_RESULT, true)
                                }
                                // A persistent ownership marker, never a success flag.
                                pin(selected.file).outputStream().use { marker ->
                                    marker.write("shared".toByteArray()); marker.fd.sync()
                                }
                                selected.phase = "launched"
                                try { activity.startActivityForResult(systemActivity(intent), INSTALL_REQUEST) }
                                catch (_: Exception) {
                                    selected.phase = "prepared"
                                    if (!selected.historicalPin) pin(selected.file).delete()
                                    throw InstallRejected("installerUnavailable")
                                }
                                busy.set(false); result.success(null)
                            } catch (error: Exception) {
                                if (reserved && selected.phase != "launched") handoffs.release(selected.token)
                                busy.set(false); reject(result, error)
                            } }
                        }
                        override fun error(code: String, message: String?, details: Any?) {
                            busy.set(false); reject(result, InstallRejected("stale"))
                        }
                        override fun notImplemented() { error("stale", null, null) }
                    })
                }
            } catch (error: Exception) {
                activity.runOnUiThread { busy.set(false); reject(result, error) }
            }
        }
    }
    fun activityResult(request: Int): Boolean {
        val selected = ticket ?: return false
        if (request == SETTINGS_REQUEST && selected.phase == "settings") {
            handoffs.release(selected.token)
            selected.phase = "prepared"; return true
        }
        if (request == INSTALL_REQUEST && selected.phase == "launched") {
            handoffs.release(selected.token)
            selected.phase = "returned"
            // Only this attempt's known-finished grant is revoked. A snapshot
            // shared before process death is retained until proven obsolete.
            executor.execute { synchronized(diskGuard) {
                try {
                    handoffs.exclusive { if (!selected.historicalPin && !handoffs.owns(selected.file.path)) {
                        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.apkprovider", selected.file)
                        activity.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        pin(selected.file).delete(); selected.file.delete()
                    } }
                } catch (_: Exception) { /* Retain rather than risk unsafe deletion. */ }
            } }
            return true
        }
        return false
    }
    private fun pin(file: File) = File(root, file.name + ".pin")
    private fun deleteIfUnshared(selected: Ticket) {
        handoffs.exclusive {
            if (!handoffs.owns(selected.file.path) && !pin(selected.file).exists()) selected.file.delete()
        }
    }
    private fun cleanupObsolete() {
        val installed = inspector.installed().build
        root.listFiles()?.forEach { file ->
            if (file.canonicalFile.parentFile != root.canonicalFile) return@forEach
            if (Regex("^[a-f0-9-]{36}\\.part$").matches(file.name)) file.delete()
            val build = Regex("^([1-9][0-9]*)-[a-f0-9]{64}\\.apk$").matchEntire(file.name)
                ?.groupValues?.get(1)?.toLongOrNull()
            if (build != null && (build <= installed || !pin(file).exists())) {
                // Do not clean the currently prepared or external ticket.
                handoffs.exclusive {
                    if (ticket?.file != file && !handoffs.owns(file.path)) { file.delete(); pin(file).delete() }
                }
            }
        }
    }
    fun save(out: Bundle) {
        val selected = ticket ?: return
        out.putString("apk.token", selected.token); out.putString("apk.file", selected.file.name)
        out.putLong("apk.build", selected.target.build); out.putLong("apk.bytes", selected.target.bytes)
        out.putString("apk.sha", selected.target.sha256); out.putString("apk.phase", selected.phase)
        out.putBoolean("apk.historical", selected.historicalPin)
    }
    fun restore(saved: Bundle?) {
        if (saved == null) return
        try {
            val target = InstallTarget(saved.getLong("apk.build"), saved.getString("apk.sha") ?: "", saved.getLong("apk.bytes"))
            ApkInstallPolicy.validateTarget(target)
            val file = File(root, "${target.build}-${target.sha256}.apk")
            if (saved.getString("apk.file") != file.name) return
            val phase = saved.getString("apk.phase") ?: return
            if (phase !in setOf("settings", "launched", "returned", "prepared")) return
            ticket = Ticket(saved.getString("apk.token") ?: return, file, target, saved.getBoolean("apk.historical"), phase)
            if (phase in setOf("settings", "launched") && !handoffs.active()) handoffs.reserve(ticket!!.token, file.path)
            // Restoration only preserves ownership/result routing; it never
            // establishes validation, launches anything or records success.
        } catch (_: Exception) {}
    }
    fun close() { channel.setMethodCallHandler(null); executor.shutdown() }
}
