// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wumii: automatic crash reports.
///
/// - Errors inside the app are appended to a small file on the phone, so they
///   survive a crash ([recordError]).
/// - When the app is opened again, Android tells us why the process ended the
///   last time. If it crashed or stopped responding, a report with technical
///   details only (app version, phone model, reason, error text) is sent to
///   the Wumii server, which notifies the admin ([checkAndReport]).
///   No chat content is ever included.
abstract class CrashReporter {
  static const _channel = MethodChannel('com.jasonjackcat.wumii/crash');
  static const _lastExitKey = 'wumii.crash.last_exit_ts';
  static const _maxLogBytes = 32 * 1024;
  static const _reportReasons = {
    'crash',
    'crash_native',
    'anr',
    'initialization_failure',
  };

  static Future<File?> _logFile() async {
    if (!PlatformInfos.isMobile) return null;
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/wumii_errors.log');
  }

  static bool _writing = false;

  /// Appends an error to the on-device error log (kept small).
  static Future<void> recordError(Object error, [StackTrace? stack]) async {
    if (_writing) return;
    _writing = true;
    try {
      final file = await _logFile();
      if (file == null) return;
      final entry =
          '[${DateTime.now().toIso8601String()}] $error\n'
          '${stack?.toString().split('\n').take(15).join('\n') ?? ''}\n\n';
      await file.writeAsString(entry, mode: FileMode.append, flush: true);
      final length = await file.length();
      if (length > _maxLogBytes) {
        final bytes = await file.readAsBytes();
        await file.writeAsBytes(
          bytes.sublist(bytes.length - _maxLogBytes ~/ 2),
          flush: true,
        );
      }
    } catch (_) {
      // Never let crash logging cause more errors.
    } finally {
      _writing = false;
    }
  }

  static Future<String?> _recentErrors() async {
    try {
      final file = await _logFile();
      if (file == null || !await file.exists()) return null;
      final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      return text.length > 4000 ? text.substring(text.length - 4000) : text;
    } catch (_) {
      return null;
    }
  }

  /// Sends a report for every crash since the last check. Call once after
  /// the app was opened and the user is logged in.
  static Future<void> checkAndReport(Client client) async {
    if (!PlatformInfos.isAndroid || !client.isLogged()) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final since = prefs.getInt(_lastExitKey);
      final now = DateTime.now().millisecondsSinceEpoch;
      if (since == null) {
        // First run with this feature: don't report old history.
        await prefs.setInt(_lastExitKey, now);
        return;
      }

      final exits =
          await _channel.invokeListMethod<Map>('getExitReasons', {
            'since': since,
          }) ??
          [];
      var newest = since;
      final crashes = <Map>[];
      for (final exit in exits) {
        final ts = (exit['timestamp'] as num?)?.toInt() ?? 0;
        if (ts > newest) newest = ts;
        if (_reportReasons.contains(exit['reason'])) crashes.add(exit);
      }
      if (crashes.isEmpty) {
        if (newest > since) await prefs.setInt(_lastExitKey, newest);
        return;
      }

      final package = await PackageInfo.fromPlatform();
      final android = await DeviceInfoPlugin().androidInfo;
      final dartErrors = await _recentErrors();
      final url = client.homeserver!.resolve(
        '/_synapse/client/wumii/crash_report',
      );

      for (final crash in crashes) {
        final response = await http.post(
          url,
          headers: {
            'Authorization': 'Bearer ${client.accessToken}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'timestamp': crash['timestamp'],
            'reason': crash['reason'],
            'description': crash['description'],
            'trace': crash['trace'],
            'process': crash['process'],
            'importance': crash['importance'],
            'status': crash['status'],
            'app_version': '${package.version}+${package.buildNumber}',
            'device': '${android.manufacturer} ${android.model}',
            'android':
                '${android.version.release} (SDK ${android.version.sdkInt})',
            'dart_errors': dartErrors,
          }),
        );
        if (response.statusCode != 200) {
          Logs().w('Crash report was not accepted: ${response.statusCode}');
          return; // try again next time
        }
      }
      await prefs.setInt(_lastExitKey, newest);
      final file = await _logFile();
      if (file != null && await file.exists()) await file.delete();
      Logs().i('Sent ${crashes.length} crash report(s)');
    } catch (e, s) {
      Logs().w('Unable to send crash report', e, s);
    }
  }
}
