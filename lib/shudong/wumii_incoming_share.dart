// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:fluffychat/config/app_config.dart';
import 'package:fluffychat/shudong/contact_card.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/utils/show_scaffold_dialog.dart';
import 'package:fluffychat/widgets/fluffy_chat_app.dart';
import 'package:fluffychat/widgets/share_scaffold_dialog.dart';
import 'package:flutter/widgets.dart';
import 'package:matrix/matrix.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Text, links, photos and files shared into Wumii from other apps (LINE,
/// Facebook, ...).
///
/// This lives as long as the app, not inside the chat list: the chat list is
/// not there while the friends tab is open, and a share arriving then was lost.
abstract final class WumiiIncomingShare {
  static bool _started = false;
  static List<SharedMediaFile>? _pending;
  static BuildContext? _openDialog;

  static void start() {
    if (_started || !PlatformInfos.isMobile) return;
    _started = true;

    // A share can arrive before the home screen is there (cold start, login);
    // it waits until the router gets to it.
    FluffyChatApp.router.routerDelegate.addListener(_showPending);

    // While the app is running.
    ReceiveSharingIntent.instance.getMediaStream().listen(
      _receive,
      onError: (Object e, StackTrace s) =>
          Logs().w('Unable to receive shared content', e, s),
    );
    unawaited(_receiveInitial());
  }

  /// The share that started the app. Forget it afterwards, so that an old
  /// share never comes up again.
  static Future<void> _receiveInitial() async {
    try {
      final files = await ReceiveSharingIntent.instance.getInitialMedia();
      await ReceiveSharingIntent.instance.reset();
      _receive(files);
    } catch (e, s) {
      Logs().w('Unable to read the content the app was started with', e, s);
    }
  }

  static bool _isContactLink(String text) {
    final uri = Uri.tryParse(text.trim());
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host == ContactCard.linkHost &&
        ContactCard.userIdFromLink(uri) != null;
  }

  static void _receive(List<SharedMediaFile> received) {
    final files = received
        .where(
          (file) =>
              !file.path.startsWith(AppConfig.deepLinkPrefix) &&
              Uri.tryParse(file.path)?.scheme != 'matrix' &&
              // A tapped contact card link (https://wumii.app/u/NAME) is
              // opened by the router, not shared into a chat.
              !_isContactLink(file.path),
        )
        .toList();
    if (files.isEmpty) return;
    _pending = files;
    _showPending();
  }

  static void _showPending() {
    if (_pending == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  static void _show() {
    final files = _pending;
    final delegate = FluffyChatApp.router.routerDelegate;
    final context = delegate.navigatorKey.currentContext;
    if (files == null ||
        context == null ||
        !delegate.currentConfiguration.uri.path.startsWith('/rooms')) {
      return;
    }
    _pending = null;

    // A newer share replaces one that is still waiting for a chat.
    final openDialog = _openDialog;
    if (openDialog != null && openDialog.mounted) {
      final route = ModalRoute.of(openDialog);
      if (route != null && route.isActive) {
        Navigator.of(openDialog).removeRoute(route);
      }
    }

    showScaffoldDialog(
      context: context,
      builder: (context) {
        _openDialog = context;
        return ShareScaffoldDialog(
          items: files.map((file) {
            if ({
              SharedMediaType.text,
              SharedMediaType.url,
            }.contains(file.type)) {
              return TextShareItem(file.path);
            }
            return FileShareItem(
              XFile(
                file.path.replaceFirst('file://', ''),
                mimeType: file.mimeType,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
