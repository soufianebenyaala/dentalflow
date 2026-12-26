import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the phone application with the number. False when there is none, as on
/// most computers.
Future<bool> callPhone(String number) async {
  final digits = number.replaceAll(RegExp('[^0-9+]'), '');
  try {
    return await launchUrl(Uri(scheme: 'tel', path: digits));
  } on PlatformException {
    return false;
  }
}
