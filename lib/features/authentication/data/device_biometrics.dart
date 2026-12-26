import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Fingerprint, face or Windows Hello. Linux has none.
class DeviceBiometrics implements Biometrics {
  DeviceBiometrics([LocalAuthentication? device])
    : _device = device ?? LocalAuthentication();

  final LocalAuthentication _device;

  @override
  Future<bool> isAvailable() async {
    if (defaultTargetPlatform == TargetPlatform.linux) return false;
    try {
      return (await _device.getAvailableBiometrics()).isNotEmpty;
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> recognize(String reason) async {
    try {
      return await _device.authenticate(
        localizedReason: reason,
        // Windows chooses the method by itself and refuses this option.
        biometricOnly: defaultTargetPlatform != TargetPlatform.windows,
      );
    } on LocalAuthException {
      // Cancelled, or locked after several mistakes: the code still works.
      return false;
    } on PlatformException {
      return false;
    }
  }
}
