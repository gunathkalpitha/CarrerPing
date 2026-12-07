package lk.personal.jobseeker_alert

import java.io.File
import java.security.MessageDigest

internal class InstallRejected(val reason: String) : Exception()
internal data class InstallTarget(val build: Long, val sha256: String, val bytes: Long)
internal data class ApkIdentity(val packageName: String, val build: Long, val signers: Set<String>, val minSdk: Int = 1)

/** Process-wide protection across Activity/engine recreation. */
internal class InstallHandoffGate {
    private var owner: String? = null
    private var path: String? = null
    @Synchronized fun reserve(token: String, file: String): Boolean {
        if (owner != null) return false
        owner = token; path = file; return true
    }
    @Synchronized fun release(token: String) { if (owner == token) { owner = null; path = null } }
    @Synchronized fun active() = owner != null
    @Synchronized fun owns(file: String) = path == file
    fun <T> exclusive(block: () -> T): T = synchronized(this) { block() }
}

/** Pure security policy; Android supplies fresh PackageManager identities. */
internal object ApkInstallPolicy {
    const val MAX_BYTES = 200L * 1024 * 1024
    fun validateTarget(target: InstallTarget) {
        if (target.build !in 1..Int.MAX_VALUE.toLong() ||
            !Regex("^[a-f0-9]{64}$").matches(target.sha256) ||
            target.bytes !in 1..MAX_BYTES) throw InstallRejected("invalidFile")
    }
    fun approvedFile(root: File, path: String): File {
        // Reject traversal and symlink aliases, not just canonical escapes.
        val input = File(path)
        val canonicalRoot = root.canonicalFile
        val canonical = input.canonicalFile
        val lexical = input.absoluteFile.toPath()
        val lexicalRoot = root.absoluteFile.toPath().normalize()
        if (!input.isAbsolute || lexical != lexical.normalize() || !lexical.startsWith(lexicalRoot) ||
            !canonical.toPath().startsWith(canonicalRoot.toPath()) ||
            canonical == canonicalRoot) throw InstallRejected("pathRejected")
        val expected = File(canonicalRoot, lexicalRoot.relativize(lexical).toString()).absoluteFile
        if (canonical != expected) throw InstallRejected("pathRejected")
        if (!canonical.isFile || !canonical.canRead()) throw InstallRejected("invalidFile")
        return canonical
    }
    fun checksum(file: File, target: InstallTarget) {
        validateTarget(target)
        if (!file.isFile || file.length() != target.bytes) throw InstallRejected("invalidFile")
        val digest = MessageDigest.getInstance("SHA-256")
        var count = 0L
        file.inputStream().buffered().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                count += read
                if (count > MAX_BYTES || count > target.bytes) throw InstallRejected("integrity")
                digest.update(buffer, 0, read)
            }
        }
        if (count != target.bytes || hex(digest.digest()) != target.sha256) throw InstallRejected("integrity")
    }
    fun identity(candidate: ApkIdentity?, installed: ApkIdentity, target: InstallTarget, deviceSdk: Int = Int.MAX_VALUE) {
        val apk = candidate ?: throw InstallRejected("invalidFile")
        if (apk.packageName != installed.packageName) throw InstallRejected("packageMismatch")
        if (apk.build != target.build) throw InstallRejected("versionMismatch")
        if (apk.build <= installed.build) throw InstallRejected("downgrade")
        if (apk.minSdk < 1 || apk.minSdk > deviceSdk) throw InstallRejected("incompatible")
        // Exact current signer sets only. Shared historical certificates alone
        // do not establish the installed-data capability of a rotated key.
        if (apk.signers.isEmpty() || installed.signers.isEmpty() || apk.signers != installed.signers) {
            throw InstallRejected("signerMismatch")
        }
    }
    fun hex(bytes: ByteArray) = bytes.joinToString("") { "%02x".format(it.toInt() and 255) }
}
