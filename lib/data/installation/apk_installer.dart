import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/apk_download.dart';
import '../../domain/models/apk_installation.dart';

class ApkInstallationException implements Exception {
  const ApkInstallationException(this.failure);
  final ApkInstallationFailure failure;
}

abstract interface class ApkInstaller {
  void setLaunchGuard(bool Function(String token)? guard);
  Future<String> prepare(VerifiedApk apk);
  Future<void> validate(String token);
  Future<bool> canInstall();
  Future<void> openSettings(String token);
  Future<void> launch(String token);
  Future<String> status(String token);
  Future<void> abandon(String token);
}

class MethodChannelApkInstaller implements ApkInstaller {
  MethodChannelApkInstaller({MethodChannel? channel, bool? supported})
    : _channel = channel ?? const MethodChannel('careerping/apk_installation'),
      _supported =
          supported ??
          (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    if (_supported) {
      _channel.setMethodCallHandler((call) async {
        if (call.method != 'confirmLaunch' || call.arguments is! String) {
          return false;
        }
        return _guard?.call(call.arguments as String) ?? false;
      });
    }
  }
  final MethodChannel _channel;
  final bool _supported;
  bool Function(String)? _guard;
  @override
  void setLaunchGuard(bool Function(String token)? guard) => _guard = guard;
  Future<T?> _invoke<T>(String method, [Map<String, Object>? args]) async {
    if (!_supported) {
      throw const ApkInstallationException(ApkInstallationFailure.unsupported);
    }
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (error) {
      final failure = ApkInstallationFailure.values
          .where((f) => f.name == error.code)
          .firstOrNull;
      throw ApkInstallationException(
        failure ?? ApkInstallationFailure.installerUnavailable,
      );
    } on MissingPluginException {
      throw const ApkInstallationException(ApkInstallationFailure.unsupported);
    }
  }

  @override
  Future<String> prepare(VerifiedApk apk) async {
    final token = await _invoke<String>('prepare', {
      'path': apk.path,
      'build': apk.buildNumber,
      'sha256': apk.sha256,
      'bytes': apk.bytes,
    });
    if (token == null || token.isEmpty) {
      throw const ApkInstallationException(ApkInstallationFailure.invalidFile);
    }
    return token;
  }

  @override
  Future<void> validate(String token) =>
      _invoke<void>('validate', {'token': token});
  @override
  Future<bool> canInstall() async => await _invoke<bool>('canInstall') ?? false;
  @override
  Future<void> openSettings(String token) =>
      _invoke<void>('openSettings', {'token': token});
  @override
  Future<void> launch(String token) =>
      _invoke<void>('launch', {'token': token});
  @override
  Future<String> status(String token) async {
    final value = await _invoke<Map>('status', {'token': token});
    return value?['phase'] is String ? value!['phase'] as String : 'unknown';
  }

  @override
  Future<void> abandon(String token) =>
      _invoke<void>('abandon', {'token': token});
  void dispose() {
    _guard = null;
    if (_supported) _channel.setMethodCallHandler(null);
  }
}
