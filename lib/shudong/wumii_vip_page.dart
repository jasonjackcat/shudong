// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/wumii_keep.dart';
import 'package:fluffychat/shudong/wumii_usage_tile.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Google Play subscriptions. The server decides what each product gives
/// (wumii-plans.json "products"); the app only shows the store's price and
/// hands the purchase token to the server, which checks it with Google.
class WumiiBilling {
  /// Products sold in the app. Must match the Play Console subscription ids.
  static const Set<String> productIds = {'wumii_vip_monthly'};

  static bool get supported => PlatformInfos.isAndroid;

  static Uri _uri(Client client, String path) =>
      client.homeserver!.resolve('/_synapse/client/wumii/billing/$path');

  static Map<String, String> _auth(Client client) => {
    'Authorization': 'Bearer ${client.accessToken}',
    'Content-Type': 'application/json',
  };

  /// The server's billing info: whether payments are on, and the account id
  /// to attach to purchases (so a purchase can't be moved to another account).
  static Future<({bool enabled, String accountId})?> info(Client client) async {
    try {
      final resp = await client.httpClient
          .get(_uri(client, 'google'), headers: _auth(client))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final j = jsonDecode(resp.body) as Map;
      return (
        enabled: j['enabled'] == true,
        accountId: j['account_id'] as String,
      );
    } catch (e) {
      Logs().w('Could not load billing info', e);
      return null;
    }
  }

  /// Sends a purchase to the server. Returns null on success, otherwise the
  /// server's error code.
  static Future<String?> verify(Client client, PurchaseDetails p) async {
    try {
      final resp = await client.httpClient
          .post(
            _uri(client, 'google'),
            headers: _auth(client),
            body: jsonEncode({
              'product_id': p.productID,
              'purchase_token': p.verificationData.serverVerificationData,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) return null;
      try {
        return (jsonDecode(resp.body) as Map)['errcode'] as String? ??
            'HTTP ${resp.statusCode}';
      } catch (_) {
        return 'HTTP ${resp.statusCode}';
      }
    } catch (e) {
      Logs().w('Could not verify purchase', e);
      return 'NETWORK';
    }
  }
}

class WumiiVipPage extends StatefulWidget {
  const WumiiVipPage({super.key});

  @override
  State<WumiiVipPage> createState() => _WumiiVipPageState();
}

class _WumiiVipPageState extends State<WumiiVipPage> {
  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  WumiiPlan? _plan;
  bool _billingOn = false;
  String? _accountId;
  List<ProductDetails> _products = [];
  bool _loading = true;
  bool _busy = false;
  String? _notice;

  Client get _client => Matrix.of(context).client;

  @override
  void initState() {
    super.initState();
    if (WumiiBilling.supported) {
      _sub = _iap.purchaseStream.listen(
        _onPurchases,
        onError: (Object e) => Logs().w('Purchase stream error', e),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final client = _client;
    final plan = await WumiiPlan.fetch(client);
    var on = false;
    String? accountId;
    var products = <ProductDetails>[];
    if (WumiiBilling.supported) {
      final info = await WumiiBilling.info(client);
      on = info?.enabled ?? false;
      accountId = info?.accountId;
      if (on && await _iap.isAvailable()) {
        final resp = await _iap.queryProductDetails(WumiiBilling.productIds);
        // A subscription comes back once per offer; keep one per product.
        final seen = <String>{};
        products = resp.productDetails.where((p) => seen.add(p.id)).toList();
      }
    }
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _billingOn = on;
      _accountId = accountId;
      _products = products;
      _loading = false;
    });
  }

  Future<void> _buy(ProductDetails product) async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    final param = GooglePlayPurchaseParam(
      productDetails: product,
      applicationUserName: _accountId,
      offerToken: product is GooglePlayProductDetails
          ? product.offerToken
          : null,
    );
    try {
      final started = await _iap.buyNonConsumable(purchaseParam: param);
      if (!started && mounted) setState(() => _busy = false);
    } catch (e) {
      Logs().w('Could not start purchase', e);
      if (mounted) {
        setState(() {
          _busy = false;
          _notice = ShudongStrings.of(context).vipBuyFailed;
        });
      }
    }
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _iap.restorePurchases(applicationUserName: _accountId);
    } catch (e) {
      Logs().w('Could not restore purchases', e);
    }
    // Restored purchases arrive on the stream; give it a moment.
    await Future.delayed(const Duration(seconds: 3));
    if (mounted) setState(() => _busy = false);
    await _load();
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    final s = ShudongStrings.of(context);
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.pending:
          if (mounted) setState(() => _notice = s.vipPending);
          continue;
        case PurchaseStatus.canceled:
          if (mounted) setState(() => _busy = false);
        case PurchaseStatus.error:
          if (mounted) {
            setState(() {
              _busy = false;
              _notice = s.vipBuyFailed;
            });
          }
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final error = await WumiiBilling.verify(_client, p);
          if (error == null) {
            // Only finish the purchase once the server has recorded it, so
            // a failed check is retried next time instead of being lost.
            if (p.pendingCompletePurchase) await _iap.completePurchase(p);
            if (mounted) setState(() => _notice = s.vipThanks);
          } else if (mounted) {
            setState(
              () => _notice = error == 'WUMII_PURCHASE_IN_USE'
                  ? s.vipInUse
                  : s.vipVerifyFailed,
            );
          }
          if (mounted) setState(() => _busy = false);
          await _load();
          continue;
      }
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final theme = Theme.of(context);
    final plan = _plan;
    final exp = plan?.expires;
    return Scaffold(
      appBar: AppBar(title: Text(s.vipTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator.adaptive())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (plan != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.workspace_premium_outlined),
                      title: Text(s.vipCurrent(plan.planName)),
                      subtitle: Text(
                        [
                          if (plan.dailyLimit != null)
                            s.vipDaily(
                              WumiiUsage.formatBytes(plan.dailyLimit!),
                            ),
                          s.vipKeep(WumiiUsage.formatBytes(plan.keepLimit)),
                          if (exp != null)
                            s.vipUntil(
                              '${exp.year}/${exp.month}/${exp.day} '
                              '${exp.hour.toString().padLeft(2, '0')}:'
                              '${exp.minute.toString().padLeft(2, '0')}',
                            ),
                        ].join('\n'),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Text(s.vipWhat, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final o in plan?.offers ?? const [])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      s.vipOffer(
                        o.name,
                        o.dailyLimit == null
                            ? null
                            : WumiiUsage.formatBytes(o.dailyLimit!),
                        WumiiUsage.formatBytes(o.keepLimit),
                      ),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                Text(s.vipWhatBody),
                const SizedBox(height: 24),
                if (!WumiiBilling.supported)
                  Text(s.vipAndroidOnly)
                else if (!_billingOn)
                  Text(s.vipNotYet)
                else if (_products.isEmpty)
                  Text(s.vipNoProducts)
                else
                  for (final p in _products)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FilledButton(
                        onPressed: _busy ? null : () => _buy(p),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(s.vipBuy(p.price)),
                        ),
                      ),
                    ),
                if (_notice != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _notice!,
                    style: TextStyle(color: theme.colorScheme.primary),
                  ),
                ],
                if (WumiiBilling.supported && _billingOn) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : _restore,
                    child: Text(s.vipRestore),
                  ),
                ],
                if (WumiiBilling.supported && _billingOn) ...[
                  const SizedBox(height: 16),
                  Text(
                    s.vipFinePrint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

/// Settings row: current plan, opens the VIP page.
class WumiiPlanTile extends StatefulWidget {
  const WumiiPlanTile({super.key});

  @override
  State<WumiiPlanTile> createState() => _WumiiPlanTileState();
}

class _WumiiPlanTileState extends State<WumiiPlanTile> {
  Future<WumiiPlan?>? _plan;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _plan ??= WumiiPlan.fetch(Matrix.of(context).client);
  }

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    return FutureBuilder<WumiiPlan?>(
      future: _plan,
      builder: (context, snap) {
        final plan = snap.data;
        if (plan == null) return const SizedBox.shrink();
        return ListTile(
          leading: const Icon(Icons.workspace_premium_outlined),
          title: Text(s.vipTitle),
          subtitle: Text(s.vipCurrent(plan.planName)),
          trailing: const Icon(Icons.chevron_right_outlined),
          onTap: () async {
            await Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const WumiiVipPage()));
            if (mounted) {
              setState(
                () => _plan = WumiiPlan.fetch(Matrix.of(context).client),
              );
            }
          },
        );
      },
    );
  }
}
