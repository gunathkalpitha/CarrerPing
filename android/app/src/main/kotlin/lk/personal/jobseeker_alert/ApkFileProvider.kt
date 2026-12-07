package lk.personal.jobseeker_alert

import android.net.Uri
import android.os.ParcelFileDescriptor
import androidx.core.content.FileProvider
import java.io.FileNotFoundException

/** The installer can only open an explicitly granted URI for reading. */
class ApkFileProvider : FileProvider() {
    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        if (mode != "r") throw FileNotFoundException("Read-only APK provider")
        return super.openFile(uri, mode) ?: throw FileNotFoundException("APK unavailable")
    }
}
