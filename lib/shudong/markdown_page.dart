// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/widgets/layouts/max_width_body.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a Markdown file bundled as an asset (see pubspec.yaml), so the
/// in-app text is always the same as the file in the repository.
class MarkdownAssetPage extends StatelessWidget {
  final String title;
  final String asset;

  const MarkdownAssetPage({
    required this.title,
    required this.asset,
    super.key,
  });

  /// PRIVACY.md, the same privacy text as on GitHub.
  static Route<void> privacy(BuildContext context) => MaterialPageRoute(
    builder: (_) =>
        MarkdownAssetPage(title: L10n.of(context).privacy, asset: 'PRIVACY.md'),
  );

  /// TERMS.md, the terms of use.
  static Route<void> terms(BuildContext context) => MaterialPageRoute(
    builder: (_) => MarkdownAssetPage(
      title: ShudongStrings.of(context).termsTitle,
      asset: 'TERMS.md',
    ),
  );

  /// WUMII_CHANGELOG.md, Wumii's own release notes.
  static Route<void> changelog(BuildContext context) => MaterialPageRoute(
    builder: (_) => MarkdownAssetPage(
      title: L10n.of(context).changelog,
      asset: 'WUMII_CHANGELOG.md',
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: FutureBuilder<String>(
        future: rootBundle.loadString(asset),
        builder: (context, snapshot) {
          final text = snapshot.data;
          if (text == null) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }
          return MaxWidthBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: SelectionArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _render(context, text),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Minimal Markdown: # / ## headings, "- " list items, **bold**,
  /// paragraphs. HTML comments (the SPDX header) are skipped.
  static List<Widget> _render(BuildContext context, String markdown) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyLarge?.copyWith(height: 1.7);
    final widgets = <Widget>[];
    final paragraph = <String>[];

    void flush() {
      if (paragraph.isEmpty) return;
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text.rich(_inline(paragraph.join('\n'), body)),
        ),
      );
      paragraph.clear();
    }

    final source = markdown.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    for (final raw in source.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        flush();
      } else if (line.startsWith('## ')) {
        flush();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              line.substring(3),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      } else if (line.startsWith('# ')) {
        flush();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              line.substring(2),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      } else if (line.startsWith('- ')) {
        flush();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('・', style: body),
                Expanded(child: Text.rich(_inline(line.substring(2), body))),
              ],
            ),
          ),
        );
      } else {
        paragraph.add(line.trim());
      }
    }
    flush();
    return widgets;
  }

  static TextSpan _inline(String text, TextStyle? style) {
    final parts = text.split('**');
    return TextSpan(
      style: style,
      children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i],
            style: i.isOdd
                ? const TextStyle(fontWeight: FontWeight.bold)
                : null,
          ),
      ],
    );
  }
}
