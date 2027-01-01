import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_update/in_app_update.dart';

/// This app on this phone: its version code, and whether Google Play put it there.
typedef InstalledApp = ({int code, bool fromPlay});

/// What Google Play has for this phone.
typedef PlayAnswer = ({bool newer, bool inside, bool downloaded});

/// Google Play, and the page of this app there.
class AppStore {
  const AppStore();

  static const _channel = MethodChannel('dars/app');

  /// Nothing where there is no Google Play at all.
  Future<InstalledApp?> installed() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final about = await _channel.invokeMapMethod<String, Object>('installed');
      return about == null ? null : (code: about['code']! as int, fromPlay: about['fromPlay']! as bool);
    } on Object {
      return null;
    }
  }

  /// Nothing when Play does not know: the app came another way, or there is no Play on the phone.
  Future<PlayAnswer?> ask(InstalledApp app) async {
    try {
      final info = await InAppUpdate.checkForUpdate();
      // The bundle of a version has one more than its APK (tools/release.py): that is the same version, not a new one.
      final newer =
          info.updateAvailability == UpdateAvailability.updateAvailable &&
          (info.availableVersionCode ?? 0) > app.code + 1;
      return (
        newer: newer,
        inside: newer && info.flexibleUpdateAllowed,
        downloaded: info.installStatus == InstallStatus.downloaded,
      );
    } on Object {
      return null;
    }
  }

  /// As in the Khatmah app: Google Play asks the user and downloads while the app goes on. Whether the new version is
  /// ready to start.
  Future<bool> download() async {
    try {
      return await InAppUpdate.startFlexibleUpdate() == AppUpdateResult.success;
    } on Object {
      return false;
    }
  }

  /// Installs the downloaded version and opens it. It only returns when that did not work.
  Future<bool> restart() async {
    try {
      await InAppUpdate.completeFlexibleUpdate();
      return true;
    } on Object {
      return false;
    }
  }

  Future<void> openPage() async {
    try {
      await _channel.invokeMethod<void>('openStore');
    } on Object {
      // No Play and no browser: nothing to open.
    }
  }
}
