// SPDX-License-Identifier: AGPL-3.0-or-later

// Wumii: one Google AdSense unit for the web app.

import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

bool _scriptAdded = false;
final Set<String> _registered = {};

void _addScript(String client) {
  if (_scriptAdded) return;
  _scriptAdded = true;
  final script = web.HTMLScriptElement()
    ..async = true
    ..src =
        'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js'
        '?client=$client'
    ..crossOrigin = 'anonymous';
  web.document.head?.append(script);
}

Widget buildAdSenseSlot({
  required String client,
  required String slot,
  required double height,
}) {
  _addScript(client);
  final viewType = 'wumii-adsense-$slot';
  if (_registered.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int id) {
      final box = web.HTMLDivElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.overflow = 'hidden';
      final ins = web.document.createElement('ins')
        ..className = 'adsbygoogle'
        ..setAttribute('style', 'display:block;width:100%;height:100%')
        ..setAttribute('data-ad-client', client)
        ..setAttribute('data-ad-slot', slot);
      // A script element runs once it is attached to the page, which is
      // after the <ins> above it is there.
      final push = web.HTMLScriptElement()
        ..text = '(adsbygoogle = window.adsbygoogle || []).push({});';
      box
        ..append(ins)
        ..append(push);
      return box;
    });
  }
  return SizedBox(
    height: height,
    child: HtmlElementView(viewType: viewType),
  );
}

/// `?wumii_ad_preview` in the address shows where the ad goes before an
/// AdSense account is set up (for checking the layout only).
bool adPreviewRequested() =>
    web.window.location.search.contains('wumii_ad_preview');
