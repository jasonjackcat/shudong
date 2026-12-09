// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart';

import 'web_push_js_stub.dart'
    if (dart.library.js_interop) 'web_push_js_web.dart'
    as js;

/// Wumii: Web Push for the web version, so notifications arrive even when
/// Wumii is closed (also the only way on iPhone, where the web version is
/// added to the home screen).
///
/// The browser gives us a push address; we register it with Synapse as a
/// pusher, and Synapse hands new messages to our Sygnal gateway, which sends
/// them to the browser's push service. web/wumii_sw.js shows them.
abstract class WumiiWebPush {
  /// Public half of the push key made by wumii-server/setup-webpush.sh.
  /// (Public on purpose; the private half stays on the server.)
  static const String vapidPublicKey =
      'BFG1HI12ajEm0SCTkR3e6VaLb2__HhdPAYYVsoZZlLjlrXQK6mAmMR-FPT00w7-ySnu1fevhlEq7BF44TY6nea0';

  static const String _gateway = 'http://sygnal:5000/_matrix/push/v1/notify';

  /// Matches the "app.wumii.web.*" app in the Sygnal config.
  static const String _appIdPrefix = 'app.wumii.web.';

  /// True once this browser gets pushes; then the background script shows
  /// notifications and the page shows fewer of its own.
  static bool active = false;

  static bool get supported => kIsWeb && js.pushSupported();

  static bool get isIOS => kIsWeb && js.isIOS();

  /// Turns on pushes for [client]. Pass [prompt] only from a button tap
  /// (asks the browser for permission); otherwise it only renews pushes
  /// the user already allowed.
  static Future<bool> enable(Client client, {bool prompt = false}) async {
    if (!supported || !client.isLogged()) return false;
    try {
      final json = await js.subscribe(vapidPublicKey, prompt);
      if (json == null) return false;
      final subscription = jsonDecode(json) as Map<String, dynamic>;
      final p256dh = subscription['p256dh'] as String;
      final endpoint = subscription['endpoint'] as String;
      final auth = subscription['auth'] as String;

      var appId = '$_appIdPrefix${client.deviceID}';
      if (appId.length > 64) appId = appId.substring(0, 64);

      final pushers = await client.getPushers() ?? [];
      if (pushers.any(
        (p) =>
            p.appId == appId &&
            p.pushkey == p256dh &&
            p.data.additionalProperties['endpoint'] == endpoint &&
            p.data.additionalProperties['auth'] == auth,
      )) {
        active = true;
        return true;
      }
      for (final old in pushers.where((p) => p.appId == appId)) {
        try {
          await client.deletePusher(old);
        } catch (_) {}
      }
      await client.postPusher(
        Pusher(
          pushkey: p256dh,
          appId: appId,
          appDisplayName: 'Wumii',
          deviceDisplayName: 'Wumii Web',
          lang: 'zh-TW',
          kind: 'http',
          data: PusherData(
            url: Uri.parse(_gateway),
            additionalProperties: {
              'endpoint': endpoint,
              'auth': auth,
              // Skip pushes that only update unread counts: iPhone wants a
              // visible notification for every push.
              'events_only': true,
            },
          ),
        ),
        append: true,
      );
      active = true;
      Logs().i('[WebPush] Pushes on for ${client.deviceID}');
      return true;
    } catch (e, s) {
      Logs().w('[WebPush] Unable to turn on pushes', e, s);
      return false;
    }
  }
}
