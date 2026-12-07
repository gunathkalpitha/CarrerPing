package lk.personal.jobseeker_alert

import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.security.MessageDigest

class ApkInstallPolicyTest {
    @get:Rule val temporary = TemporaryFolder()
    private val installed = ApkIdentity("lk.personal.jobseeker_alert", 3, setOf("release-key"))
    private val candidate = installed.copy(build = 4)
    private val sha = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    private val target = InstallTarget(4, sha, 3)
    private fun rejected(reason: String, block: () -> Unit) {
        try { block(); fail("Expected rejection") }
        catch (error: InstallRejected) { assertEquals(reason, error.reason) }
    }
    @Test fun verifiedIdentityAndBytesAreAccepted() {
        val root = temporary.newFolder("apk")
        val file = File(root, "payload.apk").apply { writeText("abc") }
        assertEquals(file.canonicalFile, ApkInstallPolicy.approvedFile(root, file.path))
        ApkInstallPolicy.checksum(file, target)
        ApkInstallPolicy.identity(candidate, installed, target)
    }
    @Test fun differentPackageIsRejected() = rejected("packageMismatch") {
        ApkInstallPolicy.identity(candidate.copy(packageName = "evil.package"), installed, target)
    }
    @Test fun remoteVersionMismatchIsRejected() = rejected("versionMismatch") {
        ApkInstallPolicy.identity(candidate.copy(build = 5), installed, target)
    }
    @Test fun equalVersionIsRejected() = rejected("downgrade") {
        ApkInstallPolicy.identity(candidate.copy(build = 3), installed, target.copy(build = 3))
    }
    @Test fun downgradeIsRejected() = rejected("downgrade") {
        ApkInstallPolicy.identity(candidate.copy(build = 2), installed, target.copy(build = 2))
    }
    @Test fun mismatchedSignerIsRejected() = rejected("signerMismatch") {
        ApkInstallPolicy.identity(candidate.copy(signers = setOf("debug-key")), installed, target)
    }
    @Test fun unknownSignerIsRejected() = rejected("signerMismatch") {
        ApkInstallPolicy.identity(candidate.copy(signers = emptySet()), installed, target)
    }
    @Test fun unknownInstalledSignerIsRejected() = rejected("signerMismatch") {
        ApkInstallPolicy.identity(candidate, installed.copy(signers = emptySet()), target)
    }
    @Test fun exactMultipleSignerSetIsAccepted() {
        ApkInstallPolicy.identity(candidate.copy(signers = setOf("a", "b")),
            installed.copy(signers = setOf("b", "a")), target)
    }
    @Test fun signerSubsetIsRejected() = rejected("signerMismatch") {
        ApkInstallPolicy.identity(candidate.copy(signers = setOf("a")),
            installed.copy(signers = setOf("a", "b")), target)
    }
    @Test fun rotatedCurrentKeyIsConservativelyRejected() = rejected("signerMismatch") {
        ApkInstallPolicy.identity(candidate.copy(signers = setOf("rotated-current-key")), installed, target)
    }
    @Test fun malformedArchiveIdentityIsRejected() = rejected("invalidFile") {
        ApkInstallPolicy.identity(null, installed, target)
    }
    @Test fun modifiedApkIsRejectedImmediatelyBeforeInstall() {
        val file = temporary.newFile("payload.apk").apply { writeText("abc") }
        ApkInstallPolicy.checksum(file, target)
        file.writeText("abd")
        rejected("integrity") { ApkInstallPolicy.checksum(file, target) }
    }
    @Test fun missingApkIsRejected() = rejected("invalidFile") {
        ApkInstallPolicy.checksum(File(temporary.root, "missing.apk"), target)
    }
    @Test fun changedSizeIsRejected() = rejected("invalidFile") {
        ApkInstallPolicy.checksum(temporary.newFile("payload.apk").apply { writeText("ab") }, target)
    }
    @Test fun invalidChecksumMetadataIsRejected() = rejected("invalidFile") {
        ApkInstallPolicy.validateTarget(target.copy(sha256 = "g".repeat(64)))
    }
    @Test fun oversizeTargetIsRejected() = rejected("invalidFile") {
        ApkInstallPolicy.validateTarget(target.copy(bytes = ApkInstallPolicy.MAX_BYTES + 1))
    }
    @Test fun arbitrarySiblingPathsAreRejected() {
        val root = temporary.newFolder("approved")
        val other = temporary.newFile("other.apk")
        rejected("pathRejected") { ApkInstallPolicy.approvedFile(root, other.path) }
    }
    @Test fun traversalPathsAreRejectedEvenWhenTheyResolveInsideRoot() {
        val root = temporary.newFolder("approved")
        File(root, "child").mkdir()
        File(root, "payload.apk").writeText("abc")
        rejected("pathRejected") { ApkInstallPolicy.approvedFile(root, File(root, "child/../payload.apk").path) }
    }
    @Test fun rootAndRelativePathsAreRejected() {
        val root = temporary.newFolder("approved")
        rejected("pathRejected") { ApkInstallPolicy.approvedFile(root, root.path) }
        rejected("pathRejected") { ApkInstallPolicy.approvedFile(root, "payload.apk") }
    }
    @Test fun actualInstalledVersionIsUsedAfterRestart() {
        ApkInstallPolicy.identity(candidate, installed, target)
        rejected("downgrade") { ApkInstallPolicy.identity(candidate, installed.copy(build = 4), target) }
    }
    @Test fun candidateRequiringANewerAndroidVersionIsRejected() = rejected("incompatible") {
        ApkInstallPolicy.identity(candidate.copy(minSdk = 35), installed, target, deviceSdk = 26)
    }
    @Test fun handoffGateRejectsDuplicateActivitiesAndKeepsFileOwned() {
        val gate = InstallHandoffGate()
        assertTrue(gate.reserve("first", "verified.apk"))
        assertFalse(gate.reserve("second", "other.apk"))
        gate.release("wrong")
        assertTrue(gate.active()); assertTrue(gate.owns("verified.apk"))
        gate.release("first")
        assertFalse(gate.active()); assertFalse(gate.owns("verified.apk"))
        assertTrue(gate.reserve("second", "other.apk"))
    }
}
