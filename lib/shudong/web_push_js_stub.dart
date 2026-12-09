// SPDX-License-Identifier: AGPL-3.0-or-later

// Wumii: non-web stand-ins for web_push_js_web.dart.

bool pushSupported() => false;

bool isIOS() => false;

Future<String?> subscribe(String vapidKey, bool prompt) async => null;
