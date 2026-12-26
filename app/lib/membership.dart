part of 'main.dart';

const packFeatures = {
  'yuki': 'Yuki AI',
  'arcade': 'Arcade',
  'scenes': 'Scenes',
  'story': 'Story theatre',
  'battle': 'Battle Royale',
};
const terms = [1, 3, 6, 12];
String rupees(int amount) =>
    '₹${(amount / 100).toStringAsFixed(amount % 100 == 0 ? 0 : 2)}';
String paidDate(int timestamp) => DateTime.fromMillisecondsSinceEpoch(
  timestamp,
).toLocal().toString().split(' ').first;
bool get directCheckout =>
    kIsWeb ||
    (defaultTargetPlatform == TargetPlatform.android &&
        const bool.fromEnvironment('BENGO_DIRECT_APK', defaultValue: true));

class Membership extends StatefulWidget {
  const Membership(this.h, {super.key, this.newAccount = false});
  final Hub h;
  final bool newAccount;
  @override
  State<Membership> createState() => _MembershipState();
}

class _MembershipState extends State<Membership> with WidgetsBindingObserver {
  Hub get h => widget.h;
  final code = TextEditingController(), receipt = TextEditingController();
  Obj? info, quote;
  int months = 3;
  bool working = false;
  String error = '';
  bool checking = false;
  bool simulated = false;
  Future<void> reconcile() async {
    final o = info?['pending'];
    if (o?['sandbox'] == true) {
      final result = await h.api('membership/razorpay/status', {'id': o['id']});
      if (!mounted) return;
      if (result['status'] == 'simulated') simulated = true;
    }
    await load();
  }

  bool? preferQR;
  bool get useQR => preferQR ?? MediaQuery.sizeOf(context).width >= 600;
  Widget methods(bool available) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final qr in [false, true])
        ChoiceChip(
          showCheckmark: false,
          selected: qr == useQR,
          avatar: Icon(
            qr ? Icons.qr_code_rounded : Icons.phone_android_rounded,
            size: 17,
          ),
          label: Text(qr ? 'Scan QR' : 'UPI app'),
          onSelected: working || !available
              ? null
              : (_) => setState(() => preferQR = qr),
        ),
    ],
  );
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(work(load));
    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      final expiry = info?['current']?['expires'];
      if (expiry != null &&
          DateTime.now().millisecondsSinceEpoch + h.serverOffset >= expiry) {
        quote = null;
        unawaited(work(load));
        return;
      }
      if (mounted &&
          info?['pending']?['status'] == 'open' &&
          DateTime.now().millisecondsSinceEpoch + h.serverOffset >=
              info!['pending']['expires']) {
        unawaited(work(load));
      }
      if (mounted &&
          info?['pending'] != null &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(checkStatus());
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    code.dispose();
    receipt.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && info?['pending'] != null) {
      unawaited(checkStatus());
    }
  }

  Future<void> checkStatus() async {
    if (checking ||
        working ||
        (info?['pending']?['status'] != 'review' &&
            info?['pending']?['sandbox'] != true)) {
      return;
    }
    checking = true;
    try {
      await reconcile();
      if (mounted) setState(() {});
    } catch (_) {
      /* Manual refresh remains available. */
    } finally {
      checking = false;
    }
  }

  Future<void> work(Future<void> Function() fn) async {
    if (working || !mounted || checking) return;
    setState(() {
      working = true;
      error = '';
    });
    try {
      await fn();
    } catch (e) {
      if (mounted) error = e.toString();
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> load() async {
    final result = await h.api('membership');
    if (!mounted) return;
    if (result['current']?['fullFree'] == true) {
      h.update(() => h.data['membership'] = result['current']);
      h.go('Today');
      await h.refresh();
      return;
    }
    final old = h.data['membership'];
    if (info?['pending']?['sandbox'] == true &&
        result['pending'] == null &&
        result['current']['sandbox'] == true &&
        result['current']['expires'] != null &&
        result['current']['expires'] != info?['current']?['expires']) {
      simulated = true;
      error = '';
    }
    info = result;
    final current = result['current'];
    if (old?['expires'] != current['expires'] || old?['id'] != current['id']) {
      await h.refresh();
    }
    if (mounted) h.update(() => h.data['membership'] = current);
  }

  void leave() {
    if (checking) return;
    h.tab('Today');
    if (widget.newAccount) unawaited(h.firstGuide('Today'));
  }

  Widget button(String name, IconData icon, Future<void> Function() fn) =>
      action(name, icon, working ? null : () => work(fn));
  Widget amountLine(String name, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: txt(name, 14)),
        txt(rupees(value), 15, value < 0 ? jade : ink, FontWeight.w800),
      ],
    ),
  );
  Widget pack(Obj p, Obj current) {
    final free = p['id'] == 1, selected = current['id'] == p['id'];
    final base = p['price'] * months as int;
    final discount = p['discounts'][terms.indexOf(months)] as int;
    final price = base - (base * discount / 100).round();
    final blocked = !free && current['id'] != 1 && !selected;
    final accent = free
        ? const Color(0xffffac70)
        : p['features']['yuki'] == true
        ? const Color(0xff73e1ff)
        : const Color(0xffff88bb);
    return Material(
      color: const Color(0xff141431),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      elevation: 5,
      shadowColor: accent.withValues(alpha: .42),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: double.infinity, height: 4, color: accent),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
            child: Column(
              children: [
                txt(p['name'], 21, accent, FontWeight.w900),
                gap(2),
                txt(
                  free ? 'Free' : '${rupees(price)}  ·  $months mo',
                  18,
                  Colors.white,
                  FontWeight.w900,
                ),
                txt(
                  free
                      ? 'No expiry'
                      : discount > 0
                      ? 'Save $discount%'
                      : 'Monthly plan',
                  12,
                  accent,
                ),
                const Divider(color: Colors.white24, height: 20),
                for (final e in {
                  'core': 'Core lessons',
                  ...packFeatures,
                }.entries)
                  Builder(
                    builder: (_) {
                      final yes =
                          e.key == 'core' || p['features'][e.key] == true;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Icon(
                              yes
                                  ? Icons.check_circle_rounded
                                  : Icons.close_rounded,
                              size: 16,
                              color: yes
                                  ? const Color(0xff75efbe)
                                  : const Color(0xffff8195),
                            ),
                            gap(8),
                            Expanded(
                              child: txt(
                                e.value,
                                13,
                                yes ? Colors.white : Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          Material(
            color: accent,
            child: InkWell(
              onTap: working || free || blocked || p['active'] != true
                  ? null
                  : () => work(() async {
                      FocusScope.of(context).unfocus();
                      final result = await h.api('membership/quote', {
                        'pack': p['id'],
                        'months': months,
                        'code': code.text.trim(),
                      });
                      if (mounted) quote = result;
                    }),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.all(12),
                child: txt(
                  free
                      ? (selected ? 'Current plan' : 'Free tier')
                      : blocked
                      ? 'After expiry'
                      : p['active'] != true
                      ? 'Unavailable'
                      : selected
                      ? 'Renew'
                      : 'Buy now',
                  15,
                  ink,
                  FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget plans(Obj current) => LayoutBuilder(
    builder: (context, box) {
      final items = List<Obj>.from(info!['plans']);
      final count =
          (box.maxWidth / (214 * MediaQuery.textScalerOf(context).scale(1)))
              .floor()
              .clamp(1, 3);
      if (count == 1 &&
          current['id'] == 1 &&
          items.isNotEmpty &&
          items.first['id'] == 1) {
        items.add(items.removeAt(0));
      }
      return Wrap(
        spacing: 12,
        runSpacing: 14,
        alignment: WrapAlignment.center,
        children: [
          for (final p in items)
            SizedBox(
              width: math.min(385, (box.maxWidth - 12 * (count - 1)) / count),
              child: pack(p, current),
            ),
        ],
      );
    },
  );
  Widget review(Obj q) {
    final canPay =
        directCheckout &&
        (q['accepting'] ?? info!['current']['accepting']) == true;
    final start = q['begins'];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            color: const Color(0xff101338),
          ),
          child: Column(
            children: [
              gap(18),
              logo(54),
              gap(6),
              txt('BenGo · ${q["name"]}', 23, Colors.white, FontWeight.w900),
              gap(16),
              panel([
                label('Order summary'),
                gap(10),
                txt(
                  '${q["months"]} mo  ·  One-time payment',
                  16,
                  ink,
                  FontWeight.bold,
                ),
                if (start != null) ...[
                  gap(6),
                  sub('Expected start  ·  ${paidDate(start)}'),
                  sub('Valid until  ·  ${paidDate(q["ends"])}'),
                ],
                gap(),
                amountLine('Pack price', q['base']),
                if (q['termDiscount'] > 0)
                  amountLine('Term discount', -q['termDiscount']),
                if (q['savings'] > 0) amountLine(q['code'], -q['savings']),
                const Divider(),
                amountLine('Total due', q['amount']),
                gap(),
                label('Payment options'),
                gap(8),
                if (q['sandbox'] == true)
                  txt('Razorpay · Test payment only', 16, jade)
                else
                  methods(canPay),
                gap(),
                sub(
                  q['sandbox'] == true
                      ? 'No real charge. Return here after paying to verify test access.'
                      : canPay
                      ? 'Dates depend on bank verification. No automatic renewal.'
                      : !directCheckout
                      ? 'Payments are unavailable on this platform.'
                      : q['configured'] == false
                      ? 'Merchant UPI setup is incomplete. No payment has been taken.'
                      : 'Payments are paused. Try again later.',
                ),
                gap(),
                if (canPay)
                  button(
                    q['sandbox'] == true
                        ? 'Create test order'
                        : 'Continue to UPI',
                    Icons.arrow_forward_rounded,
                    () async {
                      final result = await h.api('membership/order', {
                        'pack': q['pack'],
                        'months': q['months'],
                        'code': q['code'],
                        'amount': q['amount'],
                        'sandbox': q['sandbox'] == true,
                      });
                      if (!mounted) return;
                      simulated = false;
                      quote = null;
                      info!['pending'] = result;
                      receipt.clear();
                    },
                  )
                else
                  button('Check availability', Icons.refresh, () async {
                    final result = await h.api('membership/quote', {
                      'pack': q['pack'],
                      'months': q['months'],
                      'code': q['code'],
                    });
                    if (mounted) quote = result;
                  }),
                Center(
                  child: TextButton(
                    onPressed: working
                        ? null
                        : () => setState(() {
                            quote = null;
                            error = '';
                          }),
                    child: const Text('Change selection'),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget pending(Obj o) {
    if (o['sandbox'] == true) {
      return panel([
        label('Razorpay · Test mode'),
        gap(),
        title('${o["name"]} · ${rupees(o["amount"])}'),
        sub(
          'No real charge. Complete the test in your browser, then return here.',
        ),
        gap(),
        SelectableText(o['id']),
        gap(),
        if (directCheckout)
          button('Open Razorpay test', Icons.open_in_new, () async {
            final uri = Uri.parse(
              defaultServer(),
            ).resolve('/checkout/${Uri.encodeComponent(o["id"])}');
            if (!await launchUrl(
              uri,
              mode: LaunchMode.externalApplication,
              webOnlyWindowName: '_blank',
            )) {
              throw 'Allow this checkout window and retry.';
            }
          }),
        gap(),
        button('Check test payment', Icons.refresh, () async {
          await reconcile();
          if (mounted && info?['pending'] != null) {
            error = 'Awaiting payment capture. You can retry checkout.';
          }
        }),
        sub('Test order expires in 30 minutes.'),
      ]);
    }
    final review = o['status'] == 'review';
    return panel([
      label(review ? 'Awaiting bank verification' : 'UPI checkout'),
      gap(8),
      title('${o["name"]} · ${rupees(o["amount"])}'),
      sub('${o["months"]} months · ${o["payee"]}'),
      gap(6),
      SelectableText(o['vpa']),
      gap(6),
      SelectableText(
        o['id'],
        style: const TextStyle(fontSize: 13, color: muted),
      ),
      gap(),
      if (review) ...[
        const Center(
          child: Icon(Icons.hourglass_top_rounded, size: 54, color: jade),
        ),
        gap(),
        txt('Reference ending ${o["last4"]} received.'),
        sub(
          'Please do not pay again. You can keep learning while your payment is checked.',
        ),
      ] else if (directCheckout) ...[
        if (o['qr'] != null) ...[
          methods(true),
          gap(8),
          if (useQR)
            Center(
              child: Image.memory(
                base64Decode(o['qr']),
                width: 226,
                height: 226,
                filterQuality: FilterQuality.none,
                semanticLabel: 'Scan with a UPI app',
              ),
            ),
          if (!useQR)
            button('Open UPI app', Icons.open_in_new, () async {
              if (DateTime.now().millisecondsSinceEpoch + h.serverOffset >=
                  o['expires']) {
                await load();
                throw 'Order expired. Please review your order history before trying again.';
              }
              final uri = Uri.parse(o['uri']);
              if (uri.scheme != 'upi' ||
                  uri.host != 'pay' ||
                  uri.queryParameters['tr'] != o['id'] ||
                  uri.queryParameters['pa'] != o['vpa'] ||
                  uri.queryParameters['am'] !=
                      (o['amount'] / 100).toStringAsFixed(2)) {
                throw 'Invalid order. Refresh and try again.';
              }
              if (!await launchUrl(
                uri,
                mode: LaunchMode.externalApplication,
                webOnlyWindowName: '_self',
              )) {
                throw 'Scan the QR from a device with a UPI app.';
              }
            }),
        ] else
          sub('New payments paused. Only submit a transfer you already made.'),
        gap(8),
        sub(
          'Check the merchant and amount in your UPI app. Pay once and submit the 12-digit UTR before ${DateTime.fromMillisecondsSinceEpoch(o["expires"]).toLocal().toString().substring(0, 16)}. Never enter your PIN here.',
        ),
        gap(),
        TextField(
          controller: receipt,
          enabled: !working,
          keyboardType: TextInputType.number,
          maxLength: 12,
          decoration: const InputDecoration(
            labelText: 'Bank UTR / UPI reference',
          ),
        ),
        button('Submit for verification', Icons.verified_outlined, () async {
          final utr = receipt.text.trim();
          if (!RegExp(r'^\d{12}$').hasMatch(utr)) {
            throw 'Enter the 12-digit reference from your payment receipt.';
          }
          await h.api('membership/receipt', {'id': o['id'], 'utr': utr});
          if (mounted) {
            receipt.clear();
            info!['pending'] = {
              ...o,
              'status': 'review',
              'last4': utr.substring(8),
            };
          }
          await load();
        }),
        Center(
          child: TextButton(
            onPressed: working
                ? null
                : () => work(() async {
                    await h.api('membership/receipt', {
                      'id': o['id'],
                      'cancel': true,
                    });
                    await load();
                  }),
            child: const Text('Cancel unpaid order'),
          ),
        ),
      ] else
        sub('Checkout is unavailable here.'),
      Center(
        child: TextButton.icon(
          onPressed: working ? null : () => work(load),
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh status'),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final current = info?['current'], open = info?['pending'];
    final enabled = directCheckout;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) {
          if (quote != null) {
            setState(() => quote = null);
          } else {
            leave();
          }
        }
      },
      child: Scaffold(
        body: FujiBackdrop(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: quote != null || open != null ? 520 : 850,
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          logo(36),
                          gap(9),
                          Expanded(
                            child: txt('Membership', 21, ink, FontWeight.w900),
                          ),
                          TextButton(
                            onPressed: leave,
                            child: Text(
                              widget.newAccount && current?['id'] == 1
                                  ? 'Continue free'
                                  : 'Done',
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (working) const LinearProgressIndicator(),
                    if (error.isNotEmpty)
                      Material(
                        color: const Color(0xffffeeee),
                        child: ListTile(
                          title: txt(error, 14, red),
                          trailing: IconButton(
                            onPressed: () => work(load),
                            icon: const Icon(Icons.refresh),
                          ),
                        ),
                      ),
                    Expanded(
                      child: ListView(
                        key: ValueKey(
                          open?['status'] ?? quote?['pack'] ?? 'list',
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
                        children: [
                          if (info != null) ...[
                            if (open != null)
                              pending(open)
                            else if (quote != null)
                              review(quote!)
                            else ...[
                              if (current['sandbox'] == true) ...[
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: 1),
                                  duration: const Duration(milliseconds: 450),
                                  builder: (context, x, child) =>
                                      Opacity(opacity: x, child: child),
                                  child: panel([
                                    label('Razorpay · Test mode'),
                                    txt(
                                      simulated
                                          ? 'Test payment verified · Access unlocked'
                                          : 'Simulated payments only',
                                      16,
                                      jade,
                                    ),
                                  ]),
                                ),
                                gap(),
                              ],
                              Vista(
                                widget.newAccount
                                    ? 'Choose your pack'
                                    : current['name'],
                                current['expires'] != null
                                    ? 'Valid until ${paidDate(current["expires"])}'
                                    : enabled
                                    ? 'One payment · No auto-renewal'
                                    : 'View membership details',
                                Icons.workspace_premium_rounded,
                              ),
                              gap(),
                              panel([
                                label('Months'),
                                gap(10),
                                Row(
                                  children: [
                                    for (final n in terms)
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.all(3),
                                          child: ChoiceChip(
                                            showCheckmark: false,
                                            label: Text('$n'),
                                            selected: n == months,
                                            onSelected: working
                                                ? null
                                                : (_) => setState(
                                                    () => months = n,
                                                  ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (enabled) ...[
                                  gap(),
                                  TextField(
                                    controller: code,
                                    enabled: !working,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    decoration: const InputDecoration(
                                      labelText: 'Promo or referral code',
                                      prefixIcon: Icon(
                                        Icons.local_offer_outlined,
                                      ),
                                    ),
                                  ),
                                ],
                              ]),
                              gap(),
                              plans(current),
                              if (enabled) ...[
                                gap(),
                                panel([
                                  label('Invite a friend'),
                                  gap(6),
                                  SelectableText(
                                    info!['referral'],
                                    style: const TextStyle(
                                      fontSize: 21,
                                      color: jade,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  sub(
                                    'They save 10% on their first payment. You get 100 XP after verification.',
                                  ),
                                  gap(),
                                  txt(
                                    '${info!["referrals"]} successful referrals',
                                  ),
                                ]),
                              ],
                            ],
                            if ((info!['orders'] as List).isNotEmpty &&
                                quote == null) ...[
                              gap(),
                              panel([
                                label('Recent orders'),
                                for (final o in info!['orders']) ...[
                                  const Divider(),
                                  txt('${o["name"]} · ${rupees(o["amount"])}'),
                                  sub(
                                    '${paidDate(o["created"])} · ${o["status"]}',
                                  ),
                                  SelectableText(
                                    o['id'],
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                                sub(
                                  'Already paid? Do not pay twice. Contact the merchant with the order ID if your transfer was delayed or rejected.',
                                ),
                              ]),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
