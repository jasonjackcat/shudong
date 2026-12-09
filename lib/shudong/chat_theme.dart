// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/widgets/mxc_image.dart';
import 'package:material_ui/material_ui.dart';

/// Wumii: built-in chat themes (chat background shipped with the app).
///
/// A theme's background is saved in the account's wallpaper setting as
/// `wumii-theme:NAME`, so it follows the user to their other devices like
/// an uploaded wallpaper does, but nothing has to be uploaded.
///
/// Each theme has a dark and a light picture and follows the app's
/// light/dark mode, so text on the background stays readable in both
/// (designed with the ui-ux-pro-max guidelines: at least 4.5:1 contrast).
abstract class WumiiChatThemes {
  static const String _scheme = 'wumii-theme';
  static final Uri starry = Uri.parse('$_scheme:starry');

  static const Set<String> _names = {'starry'};

  static String? assetFor(Uri? uri, Brightness brightness) {
    if (uri == null || uri.scheme != _scheme) return null;
    if (!_names.contains(uri.path)) return null;
    return 'assets/themes/wumii_${uri.path}_${brightness.name}.webp';
  }

  static String thumbnailFor(Uri theme, Brightness brightness) =>
      'assets/themes/wumii_${theme.path}_${brightness.name}_thumb.webp';
}

/// Shows a chat wallpaper: a built-in Wumii theme or an uploaded image.
class WumiiWallpaper extends StatelessWidget {
  final Uri? uri;
  final double? width;
  final double? height;
  final bool isThumbnail;

  const WumiiWallpaper({
    super.key,
    required this.uri,
    this.width,
    this.height,
    this.isThumbnail = false,
  });

  @override
  Widget build(BuildContext context) {
    final asset = WumiiChatThemes.assetFor(uri, Theme.of(context).brightness);
    if (asset != null) {
      return Image.asset(
        asset,
        fit: BoxFit.cover,
        width: width,
        height: height,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      );
    }
    return MxcImage(
      cacheKey: uri.toString(),
      uri: uri,
      fit: BoxFit.cover,
      width: width,
      height: height,
      isThumbnail: isThumbnail,
      placeholder: (_) => Container(),
    );
  }
}
