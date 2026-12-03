// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for confirmation, then logs the active account out and returns to the
/// start page. Same behaviour as the logout entry at the bottom of Settings.
Future<void> shudongLogout(BuildContext context) async {
  final l10n = L10n.of(context);
  final client = Matrix.of(context).client;
  final consent = await showOkCancelAlertDialog(
    useRootNavigator: false,
    context: context,
    title: l10n.areYouSureYouWantToLogout,
    message: l10n.noBackupWarning,
    isDestructive: true,
    okLabel: l10n.logout,
    cancelLabel: l10n.cancel,
  );
  if (consent != OkCancelResult.ok || !context.mounted) return;
  await showFutureLoadingDialog(context: context, future: client.logout);
  if (!context.mounted) return;
  context.go('/');
}
