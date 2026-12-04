// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:fluffychat/config/isrg_x1.dart';
import 'package:fluffychat/config/isrg_x2.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http/retry.dart' as retry;
import 'package:matrix/matrix.dart' show Logs;
import 'package:package_info_plus/package_info_plus.dart';

/// Custom HTTP client that adds the ISRG Root certificates used by Let's
/// Encrypt. Older Android versions may not include these roots in their
/// trust store, so we ship them ourselves to ensure TLS connections to
/// Let's Encrypt–signed servers continue to work.
class CustomHttpClient {
  static HttpClient customHttpClient() {
    final context = SecurityContext.defaultContext;

    try {
      context.setTrustedCertificatesBytes(utf8.encode(ISRG_X1));
      context.setTrustedCertificatesBytes(utf8.encode(ISRG_X2));
    } on TlsException catch (e) {
      if (e.osError != null &&
          e.osError!.message.contains('CERT_ALREADY_IN_HASH_TABLE')) {
      } else {
        rethrow;
      }
    }

    final client = HttpClient(context: context);
    // Wumii: tell the account service which phone this is.
    final userAgent = _userAgent;
    if (userAgent != null) client.userAgent = userAgent;
    return client;
  }

  static String? _userAgent;

  /// Builds a User-Agent like `Wumii/1.0.2 (Linux; U; Android 14; Pixel 7)`.
  /// The account service (MAS) reads the model and Android version from it
  /// for its "signed in devices" list; the Dart default `Dart/3.x (dart:io)`
  /// shows up there as "unknown device". Call before creating clients.
  static Future<void> initUserAgent() async {
    if (!PlatformInfos.isAndroid || _userAgent != null) return;
    try {
      final android = await DeviceInfoPlugin().androidInfo;
      final version = (await PackageInfo.fromPlatform()).version;
      String clean(String s) => s.replaceAll(RegExp(r'[;()/]'), ' ').trim();
      var model = clean(android.model);
      final brand = clean(android.manufacturer);
      if (brand.isNotEmpty &&
          !model.toLowerCase().startsWith(brand.toLowerCase())) {
        model = '${brand[0].toUpperCase()}${brand.substring(1)} $model';
      }
      _userAgent =
          'Wumii/$version (Linux; U; Android ${clean(android.version.release)}; $model)';
    } catch (e, s) {
      Logs().w('Unable to build the User-Agent', e, s);
    }
  }

  static http.Client createHTTPClient() => retry.RetryClient(
    PlatformInfos.isAndroid ? IOClient(customHttpClient()) : http.Client(),
  );
}
