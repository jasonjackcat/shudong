import 'dart:convert';

import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Wumii: today's upload usage, from the server's
/// /_synapse/client/wumii/usage endpoint (synapse-modules/wumii_usage.py).
/// It uses the same rolling 24 h window as Synapse's media_upload_limits,
/// so the number shown is the one that actually blocks uploads.
/// Hidden when the server doesn't have the endpoint.
class WumiiUsage {
  final int used;
  final int? limit;
  final DateTime? nextFree;

  const WumiiUsage({required this.used, this.limit, this.nextFree});

  double get fraction =>
      limit == null || limit == 0 ? 0 : (used / limit!).clamp(0.0, 1.0);

  static Future<WumiiUsage?> fetch(Client client) async {
    final homeserver = client.homeserver;
    final token = client.accessToken;
    if (homeserver == null || token == null) return null;
    try {
      final response = await http
          .get(
            homeserver.resolve('/_synapse/client/wumii/usage'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final nextFree = (json['next_free_ts'] as num?)?.toInt();
      return WumiiUsage(
        used: (json['used'] as num?)?.toInt() ?? 0,
        limit: (json['limit'] as num?)?.toInt(),
        nextFree: nextFree == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(nextFree),
      );
    } catch (e) {
      Logs().d('Wumii usage not available', e);
      return null;
    }
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    final mb = bytes / (1024 * 1024);
    if (mb >= 1024) {
      final gb = mb / 1024;
      return '${gb.toStringAsFixed(gb == gb.roundToDouble() ? 0 : 1)} GB';
    }
    return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} MB';
  }
}

class WumiiUsageTile extends StatefulWidget {
  final Client client;

  const WumiiUsageTile({required this.client, super.key});

  @override
  State<WumiiUsageTile> createState() => _WumiiUsageTileState();
}

class _WumiiUsageTileState extends State<WumiiUsageTile> {
  late Future<WumiiUsage?> _future = WumiiUsage.fetch(widget.client);

  void _refresh() => setState(() => _future = WumiiUsage.fetch(widget.client));

  @override
  Widget build(BuildContext context) {
    final strings = ShudongStrings.of(context);
    final theme = Theme.of(context);
    return FutureBuilder<WumiiUsage?>(
      future: _future,
      builder: (context, snapshot) {
        final usage = snapshot.data;
        if (snapshot.connectionState == ConnectionState.done && usage == null) {
          return const SizedBox.shrink();
        }
        final limit = usage?.limit;
        final fraction = usage?.fraction ?? 0;
        final full = usage != null && limit != null && usage.used >= limit;
        final color = full
            ? theme.colorScheme.error
            : fraction >= 0.8
            ? Colors.orange
            : theme.colorScheme.primary;
        final String subtitle;
        if (usage == null) {
          subtitle = '…';
        } else if (limit == null) {
          subtitle = strings.usageUsedNoLimit(
            WumiiUsage.formatBytes(usage.used),
          );
        } else {
          subtitle = strings.usageUsed(
            WumiiUsage.formatBytes(usage.used),
            WumiiUsage.formatBytes(limit),
          );
        }
        final nextFree = usage?.nextFree;
        return ListTile(
          leading: const Icon(Icons.data_usage_outlined),
          title: Text(strings.usageTitle),
          onTap: _refresh,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(subtitle),
              if (limit != null) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    color: color,
                    backgroundColor: color.withAlpha(40),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                full && nextFree != null
                    ? strings.usageFull(
                        TimeOfDay.fromDateTime(nextFree).format(context),
                      )
                    : strings.usageNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: full ? theme.colorScheme.error : null,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
