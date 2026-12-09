// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';

/// Wumii: on the web, Chinese characters are drawn with a font that is
/// downloaded only when it is first needed. Some widgets (like the filter
/// chips above the chat list) keep the width they measured before that font
/// arrived, so their text gets cut off. This widget builds its child again
/// from scratch every time a font has finished loading.
class RebuildOnFontLoad extends StatefulWidget {
  final Widget child;

  const RebuildOnFontLoad({required this.child, super.key});

  @override
  State<RebuildOnFontLoad> createState() => _RebuildOnFontLoadState();
}

class _RebuildOnFontLoadState extends State<RebuildOnFontLoad> {
  int _generation = 0;

  void _fontsChanged() {
    if (mounted) setState(() => _generation++);
  }

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: ValueKey(_generation), child: widget.child);
}
