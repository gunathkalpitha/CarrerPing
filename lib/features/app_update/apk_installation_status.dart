import 'package:flutter/material.dart';

import '../../domain/models/apk_installation.dart';

class ApkInstallationStatus extends StatelessWidget {
  const ApkInstallationStatus({
    super.key,
    required this.installation,
    required this.onSettings,
  });
  final ApkInstallationState installation;
  final VoidCallback? onSettings;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Keep explanation/error text readable at large text scales while the
      // settings, Later and Install actions remain outside the scroll area.
      ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .22,
        ),
        child: SingleChildScrollView(
          child: Semantics(liveRegion: true, child: Text(installation.message)),
        ),
      ),
      if (installation.busy) ...[
        const SizedBox(height: 8),
        const LinearProgressIndicator(),
      ],
      if (installation.phase == ApkInstallationPhase.permissionRequired)
        TextButton(
          onPressed: onSettings,
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Open installation settings'),
        ),
    ],
  );
}
