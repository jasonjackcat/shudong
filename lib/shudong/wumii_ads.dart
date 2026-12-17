// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:fluffychat/shudong/wumii_web_ad_stub.dart'
    if (dart.library.js_interop) 'package:fluffychat/shudong/wumii_web_ad_web.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Wumii: one always-on banner ad at the bottom of the main screens (chat
/// list, friends, settings). Never inside a chat. Everyone sees it, VIP
/// included. Android uses AdMob; the web app uses AdSense.
///
/// One [BannerAd] is loaded per app run and handed between the main screens,
/// so switching tabs doesn't request a new ad. AdMob refreshes it itself
/// (auto refresh is set in the AdMob console).
abstract class WumiiAds {
  /// TEST IDs from Google — they show "Test Ad" banners and earn nothing.
  /// Replace with Wumii's own banner unit ID from AdMob before release
  /// (the app ID lives in android/app/src/main/AndroidManifest.xml).
  static const String bannerUnitId = 'ca-app-pub-3940256099942544/9214589741';

  /// Master switch. false = no ads anywhere (no banner, no consent form, the
  /// ad SDK is never started). Turn on once the real AdMob/AdSense IDs are in.
  static const bool enabled = false;

  static bool get supported => enabled && PlatformInfos.isAndroid;

  /// Web (AdSense). Empty until Wumii's AdSense account is approved: fill in
  /// the publisher ID (ca-pub-…) and the display ad unit's slot number, and
  /// put the matching line in web/ads.txt. While empty, the web app shows no
  /// ad (add ?wumii_ad_preview to the address to see where it will go).
  static const String adsenseClient = '';
  static const String adsenseSlot = '';
  static const double webBannerHeight = 90;

  static final ValueNotifier<bool> ready = ValueNotifier(false);
  static Future<void>? _starting;

  /// Asks for consent where the law requires it (EEA, UK — the Google UMP
  /// form only shows there) and then starts the ads SDK.
  static Future<void> start() => _starting ??= _start();

  static Future<void> _start() async {
    if (!supported) return;
    try {
      final consent = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (error != null) Logs().w('Ad consent form: ${error.message}');
          consent.complete();
        }),
        (error) {
          Logs().w('Ad consent info: ${error.message}');
          consent.complete();
        },
      );
      await consent.future;
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      ready.value = true;
    } catch (e, s) {
      Logs().w('Could not start ads', e, s);
    }
  }

  // --- the one shared banner ---
  static BannerAd? _ad;
  static int _adWidth = 0;
  static final ValueNotifier<bool> loaded = ValueNotifier(false);

  /// The banner widget that currently shows the ad; others show an empty
  /// space of the same height until it is free (an ad view can only be in
  /// one place at a time).
  static Object? _owner;
  static final ValueNotifier<Object?> owner = ValueNotifier(null);

  static Future<void> _load(int width) async {
    if (_ad != null && _adWidth == width) return;
    _ad?.dispose();
    _ad = null;
    loaded.value = false;
    _adWidth = width;
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null || _adWidth != width) return;
    final ad = BannerAd(
      adUnitId: bannerUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => loaded.value = true,
        onAdFailedToLoad: (ad, error) {
          Logs().w('Banner ad failed: ${error.message}');
          ad.dispose();
          if (identical(_ad, ad)) {
            _ad = null;
            _adWidth = 0;
            loaded.value = false;
          }
        },
      ),
    );
    _ad = ad;
    await ad.load();
  }
}

/// The banner strip. Put it at the bottom of a main screen.
class WumiiAdBanner extends StatefulWidget {
  const WumiiAdBanner({super.key});

  @override
  State<WumiiAdBanner> createState() => _WumiiAdBannerState();
}

class _WumiiAdBannerState extends State<WumiiAdBanner> {
  @override
  void initState() {
    super.initState();
    if (!WumiiAds.supported) return;
    WumiiAds.start();
    WumiiAds.ready.addListener(_changed);
    WumiiAds.loaded.addListener(_changed);
    WumiiAds.owner.addListener(_claim);
    _claim();
  }

  void _claim() {
    if (WumiiAds._owner == null && mounted) {
      WumiiAds._owner = this;
      WumiiAds.owner.value = this;
    }
    _changed();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (WumiiAds.supported) {
      WumiiAds.ready.removeListener(_changed);
      WumiiAds.loaded.removeListener(_changed);
      WumiiAds.owner.removeListener(_claim);
      if (identical(WumiiAds._owner, this)) {
        WumiiAds._owner = null;
        // Let another banner (e.g. the next tab) take the ad, after this
        // frame so the ad view has left the tree first.
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => WumiiAds.owner.value = null,
        );
      }
    }
    super.dispose();
  }

  Widget _web(BuildContext context) {
    final theme = Theme.of(context);
    final Widget child;
    if (WumiiAds.adsenseClient.isNotEmpty && WumiiAds.adsenseSlot.isNotEmpty) {
      child = buildAdSenseSlot(
        client: WumiiAds.adsenseClient,
        slot: WumiiAds.adsenseSlot,
        height: WumiiAds.webBannerHeight,
      );
    } else if (adPreviewRequested()) {
      child = Container(
        height: WumiiAds.webBannerHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '廣告位置（AdSense）',
          style: TextStyle(color: theme.colorScheme.outline),
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      color: theme.colorScheme.surface,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!WumiiAds.enabled) return const SizedBox.shrink();
    if (PlatformInfos.isWeb) return _web(context);
    if (!WumiiAds.supported || !WumiiAds.ready.value) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.truncate();
        if (width <= 0) return const SizedBox.shrink();
        WumiiAds._load(width);
        final ad = WumiiAds._ad;
        final show =
            ad != null &&
            WumiiAds.loaded.value &&
            identical(WumiiAds._owner, this) &&
            WumiiAds._adWidth == width;
        final height = ad?.size.height.toDouble() ?? 0;
        // Only main screens use this, so the room is kept for the ad even
        // while another screen still holds it.
        if (height == 0) return const SizedBox.shrink();
        return Container(
          // A little space between the ad and the list above / tabs below,
          // so it isn't tapped by accident (AdMob policy).
          padding: const EdgeInsets.symmetric(vertical: 6),
          color: Theme.of(context).colorScheme.surface,
          child: SizedBox(
            width: width.toDouble(),
            height: height,
            child: show ? AdWidget(ad: ad) : null,
          ),
        );
      },
    );
  }
}
