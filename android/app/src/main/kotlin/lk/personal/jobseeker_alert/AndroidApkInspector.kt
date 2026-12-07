package lk.personal.jobseeker_alert

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import java.io.File
import java.security.MessageDigest

internal class AndroidApkInspector(private val context: Context) {
    private val pm get() = context.packageManager
    @Suppress("DEPRECATION")
    private val flags get() = if (Build.VERSION.SDK_INT >= 28)
        PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES

    fun installed(): ApkIdentity = describe(if (Build.VERSION.SDK_INT >= 33)
        pm.getPackageInfo(context.packageName, PackageManager.PackageInfoFlags.of(flags.toLong()))
        else @Suppress("DEPRECATION") pm.getPackageInfo(context.packageName, flags))

    fun archive(file: File): ApkIdentity? {
        val info = if (Build.VERSION.SDK_INT >= 33)
            pm.getPackageArchiveInfo(file.path, PackageManager.PackageInfoFlags.of(flags.toLong()))
            else @Suppress("DEPRECATION") pm.getPackageArchiveInfo(file.path, flags)
        return info?.let { describe(it) }
    }

    @Suppress("DEPRECATION")
    private fun describe(info: PackageInfo): ApkIdentity {
        val certificates = if (Build.VERSION.SDK_INT >= 28) {
            val signing = info.signingInfo
            if (signing == null) emptyArray() else if (signing.hasMultipleSigners())
                signing.apkContentsSigners ?: emptyArray()
            else signing.signingCertificateHistory?.lastOrNull()?.let { arrayOf(it) } ?: emptyArray()
        } else info.signatures ?: emptyArray()
        val signers = certificates.map { ApkInstallPolicy.hex(MessageDigest.getInstance("SHA-256").digest(it.toByteArray())) }.toSet()
        val build = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
        return ApkIdentity(info.packageName, build, signers, info.applicationInfo?.minSdkVersion ?: Int.MAX_VALUE)
    }
}
