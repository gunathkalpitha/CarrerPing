import 'package:flutter/material.dart';

import '../../domain/models/app_update_info.dart';
import '../../domain/models/apk_download.dart';
import 'apk_download_status.dart';
import '../../domain/models/apk_installation.dart';
import 'apk_installation_status.dart';

/// Rendering only: navigation, eligibility and the action are owned by presenter.
class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog({
    super.key,
    required this.installed,
    required this.info,
    required this.onUpdate,
    required this.onLater,
    this.download,
    this.onCancelDownload,
    this.otherDownloadBusy = false,
    this.installation = const ApkInstallationState(),
    this.preparedForInstallation = false,
    this.onInstall,
    this.onInstallationSettings,
    this.onDownloadAgain,
  });
  final InstalledAppVersion installed;
  final AppUpdateInfo info;
  final Future<String> Function() onUpdate;
  final VoidCallback onLater;
  final ApkDownloadState? download;
  final VoidCallback? onCancelDownload;
  final bool otherDownloadBusy;
  final ApkInstallationState installation;
  final bool preparedForInstallation;
  final VoidCallback? onInstall, onInstallationSettings, onDownloadAgain;

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  bool _busy = false;
  String? _message;

  Future<void> _update() async {
    if (_busy) return;
    setState(() => _busy = true);
    final message = await widget.onUpdate();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final downloading = widget.download?.busy ?? false;
    final showInstallation =
        widget.installation.phase != ApkInstallationPhase.idle && !downloading;
    final ready = widget.download?.phase == ApkDownloadPhase.ready;
    final installable = ready || widget.preparedForInstallation;
    final installBlocked =
        widget.installation.busy ||
        widget.installation.external ||
        widget.installation.phase == ApkInstallationPhase.permissionRequired;
    final retry =
        widget.download?.phase == ApkDownloadPhase.failed ||
        widget.download?.phase == ApkDownloadPhase.cancelled;
    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      icon: Icon(
        Icons.system_update_outlined,
        color: theme.colorScheme.primary,
      ),
      title: const Text('Update available'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'A new version of CareerPing is available.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Text(
            'Current version: ${widget.installed.version} (build ${widget.installed.buildNumber})',
          ),
          const SizedBox(height: 8),
          Text(
            'Latest version: ${widget.info.latestVersion} (build ${widget.info.latestBuildNumber})',
          ),
          const SizedBox(height: 20),
          Text('What’s new', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            widget.info.releaseNotes.trim().isEmpty
                ? 'No release notes provided.'
                : widget.info.releaseNotes,
          ),
        ],
      ),
      actions: [
        if (widget.otherDownloadBusy)
          const SizedBox(
            width: double.infinity,
            child: Text('Finishing the previous download. Please wait.'),
          ),
        if (showInstallation)
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ApkInstallationStatus(
                installation: widget.installation,
                onSettings: widget.onInstallationSettings,
              ),
            ),
          ),
        if (!showInstallation &&
            widget.download != null &&
            widget.download!.phase != ApkDownloadPhase.idle)
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ApkDownloadStatus(
                download: widget.download!,
                onCancel: widget.onCancelDownload ?? () {},
              ),
            ),
          ),
        // Keep action feedback outside the scrolling notes so it stays visible.
        if (_message != null && _message!.isNotEmpty)
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _message!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        TextButton(
          onPressed: widget.onLater,
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Later'),
        ),
        if (widget.installation.phase == ApkInstallationPhase.failed)
          TextButton(
            onPressed: widget.onDownloadAgain,
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Download again'),
          ),
        FilledButton(
          onPressed:
              _busy ||
                  downloading ||
                  widget.otherDownloadBusy ||
                  widget.installation.busy
              ? null
              : installable
              ? (installBlocked ? null : widget.onInstall)
              : _update,
          style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
          child: Text(
            downloading
                ? 'Downloading…'
                : installable
                ? 'Install update'
                : _busy
                ? 'Please wait…'
                : retry
                ? 'Retry download'
                : 'Update now',
          ),
        ),
      ],
    );
  }
}
