// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/account_config.dart';
import 'package:fluffychat/widgets/matrix.dart';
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
  static final Uri round = Uri.parse('$_scheme:round');
  static final Uri bubble = Uri.parse('$_scheme:bubble');

  /// In the order shown on the appearance settings page.
  static final List<Uri> all = [starry, round, bubble];

  static const Set<String> _names = {'starry', 'round', 'bubble'};

  static String? assetFor(Uri? uri, Brightness brightness) {
    if (uri == null || uri.scheme != _scheme) return null;
    if (!_names.contains(uri.path)) return null;
    return 'assets/themes/wumii_${uri.path}_${brightness.name}.webp';
  }

  static String thumbnailFor(Uri theme, Brightness brightness) =>
      'assets/themes/wumii_${theme.path}_${brightness.name}_thumb.webp';

  /// Message bubbles of a theme, or null when the theme keeps the app's
  /// normal bubbles (Starry Night, uploaded pictures, no wallpaper).
  /// Text on the bubbles has at least 7:1 contrast in both modes.
  static WumiiBubbleStyle? bubbleStyleFor(Uri? uri, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    switch (uri?.scheme == _scheme ? uri?.path : null) {
      // Round friends: mint for me, pink for them.
      case 'round':
        return dark
            ? const WumiiBubbleStyle(
                own: Color(0xFF2E5A46),
                onOwn: Color(0xFFE8FFF2),
                other: Color(0xFF5E2F45),
                onOther: Color(0xFFFFE8F1),
                outline: Color(0xFF120C18),
              )
            : const WumiiBubbleStyle(
                own: Color(0xFFC6F1DA),
                onOwn: Color(0xFF15301F),
                other: Color(0xFFFFDCE8),
                onOther: Color(0xFF3F1726),
                outline: Color(0xFF3A2C3A),
              );
      // Chat bubbles: lavender for me, lemon for them.
      case 'bubble':
        return dark
            ? const WumiiBubbleStyle(
                own: Color(0xFF4A3B7E),
                onOwn: Color(0xFFF1ECFF),
                other: Color(0xFF5A4C1C),
                onOther: Color(0xFFFFF6D8),
                outline: Color(0xFF0F0D1F),
              )
            : const WumiiBubbleStyle(
                own: Color(0xFFE3D8FF),
                onOwn: Color(0xFF241650),
                other: Color(0xFFFFF0B5),
                onOther: Color(0xFF3B2E00),
                outline: Color(0xFF2F2A45),
              );
    }
    return null;
  }
}

/// Wumii: message bubbles of a chat theme (see WumiiChatThemes):
/// own colors, a dark outline and a small tail like a speech bubble.
class WumiiBubbleStyle {
  final Color own;
  final Color onOwn;
  final Color other;
  final Color onOther;
  final Color outline;

  const WumiiBubbleStyle({
    required this.own,
    required this.onOwn,
    required this.other,
    required this.onOther,
    required this.outline,
  });

  Color fill(bool ownMessage) => ownMessage ? own : other;
  Color onFill(bool ownMessage) => ownMessage ? onOwn : onOther;

  ShapeDecoration decoration({
    required bool ownMessage,
    required BorderRadius borderRadius,
    bool tail = true,
    Color? color,
  }) => ShapeDecoration(
    color: color ?? fill(ownMessage),
    shape: WumiiBubbleShape(
      borderRadius: borderRadius,
      side: BorderSide(color: outline, width: 1.6),
      tail: tail
          ? (ownMessage ? AxisDirection.right : AxisDirection.left)
          : null,
    ),
  );
}

/// A rounded bubble with an outline and, optionally, a small tail near the
/// top on the left or right. The tail sits inside the box (dimensions
/// leaves room for it), so clipping to the shape keeps it.
class WumiiBubbleShape extends ShapeBorder {
  final BorderRadius borderRadius;
  final BorderSide side;
  final AxisDirection? tail;

  static const double tailWidth = 7;
  static const double _tailTop = 10;
  static const double _tailHeight = 12;

  const WumiiBubbleShape({
    required this.borderRadius,
    this.side = BorderSide.none,
    this.tail,
  });

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.only(
    left: tail == AxisDirection.left ? tailWidth : 0,
    right: tail == AxisDirection.right ? tailWidth : 0,
  );

  Path _path(Rect rect) {
    final body = Rect.fromLTRB(
      rect.left + (tail == AxisDirection.left ? tailWidth : 0),
      rect.top,
      rect.right - (tail == AxisDirection.right ? tailWidth : 0),
      rect.bottom,
    );
    final path = Path()..addRRect(borderRadius.toRRect(body));
    if (tail == null) return path;
    final top = body.top + _tailTop;
    final t = Path();
    if (tail == AxisDirection.left) {
      t
        ..moveTo(body.left + 2, top)
        ..lineTo(rect.left, top + _tailHeight * 0.35)
        ..lineTo(body.left + 2, top + _tailHeight)
        ..close();
    } else {
      t
        ..moveTo(body.right - 2, top)
        ..lineTo(rect.right, top + _tailHeight * 0.35)
        ..lineTo(body.right - 2, top + _tailHeight)
        ..close();
    }
    return Path.combine(PathOperation.union, path, t);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.strokeInset));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(
      _path(rect.deflate(side.width / 2)),
      side.toPaint()..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  ShapeBorder scale(double t) => WumiiBubbleShape(
    borderRadius: borderRadius * t,
    side: side.scale(t),
    tail: tail,
  );
}

/// Wumii: the theme background behind every page of the app. Pages have a
/// transparent scaffold (see FluffyThemes.buildTheme), so this shows through
/// on the chat list, settings and every other screen, not only in chats.
///
/// It follows the chat theme chosen in the appearance settings. An uploaded
/// wallpaper only shows in chats; the rest of the app then keeps the starry
/// background.
class WumiiAppBackground extends StatelessWidget {
  final Widget child;

  const WumiiAppBackground({super.key, required this.child});

  /// How strongly the picture shows over the plain background color. The
  /// same as the default wallpaper strength in a chat, so text stays easy
  /// to read.
  static const double _strength = 0.5;

  @override
  Widget build(BuildContext context) {
    final client = Matrix.of(context).client;
    return StreamBuilder(
      stream: client.onSync.stream.where(
        (sync) =>
            sync.accountData?.any(
              (event) =>
                  event.type ==
                  ApplicationAccountConfigExtension.accountDataKey,
            ) ??
            false,
      ),
      builder: (context, _) {
        final theme = Theme.of(context);
        final asset =
            WumiiChatThemes.assetFor(
              client.applicationAccountConfig.wallpaperUrl,
              theme.brightness,
            ) ??
            WumiiChatThemes.assetFor(WumiiChatThemes.starry, theme.brightness)!;
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: theme.colorScheme.surface,
              child: Image.asset(
                asset,
                fit: BoxFit.cover,
                opacity: const AlwaysStoppedAnimation(_strength),
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
            ),
            child,
          ],
        );
      },
    );
  }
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
