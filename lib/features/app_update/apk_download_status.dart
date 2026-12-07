import 'package:flutter/material.dart';

import '../../domain/models/apk_download.dart';

class ApkDownloadStatus extends StatelessWidget {
  const ApkDownloadStatus({
    super.key,
    required this.download,
    required this.onCancel,
  });
  final ApkDownloadState download;
  final VoidCallback onCancel;
  String _size(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} KB'
      : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(liveRegion: true, child: Text(download.message)),
      if (download.busy) ...[
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: download.phase == ApkDownloadPhase.verifying
              ? null
              : download.progress,
        ),
        const SizedBox(height: 8),
        Text(
          '${_size(download.downloadedBytes)}'
          '${download.totalBytes == null ? ' downloaded' : ' / ${_size(download.totalBytes!)}'}'
          '${download.progress == null ? '' : ' (${(download.progress! * 100).round()}%)'}',
        ),
        TextButton(
          onPressed: onCancel,
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Cancel download'),
        ),
      ],
    ],
  );
}
