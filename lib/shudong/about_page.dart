// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/app_config.dart';
import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/shudong/markdown_page.dart';
import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/widgets/layouts/max_width_body.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Wumii's own "About" page: app identity, version, links, and the
/// FluffyChat / AGPL notice (required by the license, keep it).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  // Same gradient as the app icon (scripts/shudong/make_icons.py).
  static const _gradientStart = Color(0xFFFFA05A);
  static const _gradientEnd = Color(0xFFFA646E);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ShudongStrings.of(context);
    final l10n = L10n.of(context);
    final appName = AppSettings.applicationName.value;

    return Scaffold(
      appBar: AppBar(title: Text(s.aboutTitle(appName))),
      body: MaxWidthBody(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(appName: appName, tagline: s.aboutTagline),
              const SizedBox(height: 24),
              _Section(
                children: [
                  _LinkTile(
                    icon: Icons.privacy_tip_outlined,
                    title: l10n.privacy,
                    subtitle: s.aboutPrivacySubtitle,
                    onTap: () => Navigator.of(
                      context,
                    ).push(MarkdownAssetPage.privacy(context)),
                  ),
                  _LinkTile(
                    icon: Icons.gavel_outlined,
                    title: s.termsTitle,
                    subtitle: s.aboutTermsSubtitle,
                    onTap: () => Navigator.of(
                      context,
                    ).push(MarkdownAssetPage.terms(context)),
                  ),
                  _LinkTile(
                    icon: Icons.language_outlined,
                    title: s.aboutWebsiteTitle,
                    subtitle: AppConfig.websiteUrl.replaceFirst('https://', ''),
                    onTap: () => launchUrlString(
                      AppConfig.websiteUrl,
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _LinkTile(
                    icon: Icons.new_releases_outlined,
                    title: l10n.changelog,
                    subtitle: s.aboutChangelogSubtitle,
                    onTap: () => Navigator.of(
                      context,
                    ).push(MarkdownAssetPage.changelog(context)),
                  ),
                ],
              ),
              _SectionTitle(s.aboutCreditsTitle),
              // Required by the AGPL: keep the notice and the source location.
              _Section(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(
                      s.aboutCredits(
                        appName,
                        AppConfig.sourceCodeUrl.replaceFirst('https://', ''),
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        height: 1.6,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Text(
                s.aboutFooter(appName),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String appName;
  final String tagline;

  const _Header({required this.appName, required this.tagline});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ShudongStrings.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AboutPage._gradientStart, AboutPage._gradientEnd],
        ),
      ),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(40),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Image.asset(
                'assets/logo/mini/logo_mini.png',
                width: 96,
                height: 96,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            appName,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tagline,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: Colors.white.withAlpha(230),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final info = snapshot.data;
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(60),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  info == null
                      ? ' '
                      : s.aboutVersion(info.version, info.buildNumber),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final List<Widget> children;
  const _Section({required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _LinkTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _LinkTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}
