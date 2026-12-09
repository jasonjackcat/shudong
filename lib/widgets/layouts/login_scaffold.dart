// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/app_config.dart';
import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/config/themes.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher_string.dart';

class LoginScaffold extends StatelessWidget {
  final Widget body;
  final AppBar? appBar;
  final Widget? bottomNavigationBar;

  const LoginScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobileMode = !FluffyThemes.isColumnModeByWidth(
          constraints.maxWidth,
        );
        // Wumii: Jason's purple wave picture behind a rounded card (same
        // look as the sign-in pages on auth.wumii.app).
        final card = Material(
          borderRadius: BorderRadius.circular(isMobileMode ? 24 : 28),
          clipBehavior: Clip.hardEdge,
          elevation: 12,
          shadowColor: const Color(0xFF14083C),
          child: ConstrainedBox(
            constraints: isMobileMode
                ? const BoxConstraints()
                : const BoxConstraints(maxWidth: 480, maxHeight: 640),
            child: Scaffold(
              key: const Key('LoginScaffold'),
              appBar: appBar,
              body: SafeArea(child: body),
              bottomNavigationBar: bottomNavigationBar,
            ),
          ),
        );
        return DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF2A1470),
            image: DecorationImage(
              image: AssetImage('assets/themes/wumii_wave.webp'),
              fit: BoxFit.cover,
            ),
          ),
          child: isMobileMode
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: card,
                  ),
                )
              : Column(
                  children: [
                    const SizedBox(height: 16),
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: card,
                        ),
                      ),
                    ),
                    const _PrivacyButtons(mainAxisAlignment: .center),
                  ],
                ),
        );
      },
    );
  }
}

class _PrivacyButtons extends StatelessWidget {
  final MainAxisAlignment mainAxisAlignment;
  const _PrivacyButtons({required this.mainAxisAlignment});

  @override
  Widget build(BuildContext context) {
    // Wumii: white on the purple wave background.
    const shadowTextStyle = TextStyle(
      color: Colors.white,
      shadows: [Shadow(color: Color(0x66000000), blurRadius: 6)],
    );
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          mainAxisAlignment: mainAxisAlignment,
          children: [
            TextButton(
              onPressed: () => launchUrlString(AppSettings.website.value),
              child: Text(L10n.of(context).website, style: shadowTextStyle),
            ),
            TextButton(
              onPressed: () => launchUrlString(AppConfig.supportUrl),
              child: Text(L10n.of(context).help, style: shadowTextStyle),
            ),
            TextButton(
              onPressed: () => launchUrlString(AppSettings.privacyPolicy.value),
              child: Text(L10n.of(context).privacy, style: shadowTextStyle),
            ),
            TextButton(
              onPressed: () => PlatformInfos.showDialog(context),
              child: Text(L10n.of(context).about, style: shadowTextStyle),
            ),
          ],
        ),
      ),
    );
  }
}
