// SPDX-License-Identifier: AGPL-3.0-or-later

// Wumii: calls the helpers in web/wumii_push.js.

import 'dart:js_interop';

@JS('wumiiPushSupported')
external JSBoolean? _supported();

@JS('wumiiPushIsIOS')
external JSBoolean? _isIOS();

@JS('wumiiPushSubscribe')
external JSPromise<JSString?> _subscribe(JSString vapidKey, JSBoolean prompt);

bool pushSupported() {
  try {
    return _supported()?.toDart ?? false;
  } catch (_) {
    return false;
  }
}

bool isIOS() {
  try {
    return _isIOS()?.toDart ?? false;
  } catch (_) {
    return false;
  }
}

Future<String?> subscribe(String vapidKey, bool prompt) async =>
    (await _subscribe(vapidKey.toJS, prompt.toJS).toDart)?.toDart;
