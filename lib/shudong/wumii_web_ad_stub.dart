// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// Not on the web: no AdSense slot.
Widget buildAdSenseSlot({
  required String client,
  required String slot,
  required double height,
}) => const SizedBox.shrink();

bool adPreviewRequested() => false;
