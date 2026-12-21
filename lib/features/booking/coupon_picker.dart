import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/api/api_client.dart';
import '../../core/api/bmp_api.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/json.dart';

const _maroon = Color(0xFF7B1520);
const _percentage = 1;
const _flatCart = 2;

String _rupees(dynamic value) => '₹${NumberFormat.decimalPattern('en_IN').format(numOf(value))}';

const _applyFailed = 'Could not apply the coupon. Please try again.';

bool _isShowable(Json o) =>
    str(o['_id']).isNotEmpty &&
    str(o['couponName']).isNotEmpty &&
    (intOf(o['couponType']) == _flatCart || numOf(o['amount']) > 0);

/// The coupon worth most on this cart among those whose visible rules it meets.
Json? _bestOffer(List<Json> offers, Json? cart) {
  final full = obj(obj(cart?['amounts'])['fullPayment']);
  // Package + offerings before GST, the value the backend checks the minimum on.
  final value = numOf(full['amount']) + numOf(full['discount']);
  num saving(Json o) {
    switch (intOf(o['couponType'])) {
      case _flatCart:
        return value;
      case _percentage:
        final off = value * numOf(o['amount']) / 100;
        final cap = numOf(o['maxDiscount']);
        return cap > 0 && off > cap ? cap : off;
      default:
        return numOf(o['amount']);
    }
  }

  bool allows(dynamic allowed, dynamic v) => list(allowed).isEmpty || list(allowed).contains(str(v));

  Json? best;
  for (final o in offers) {
    if (value < numOf(o['minOrderAmount']) ||
        !allows(o['allowedPackageIds'], cart?['packageId']) ||
        !allows(o['allowedPackageTypes'], cart?['packageType'])) {
      continue;
    }
    if (best == null || saving(o) > saving(best)) best = o;
  }
  return best;
}

String _headline(Json o) => switch (intOf(o['couponType'])) {
      _percentage => 'Get ${str(o['amount'])}% off',
      _flatCart => 'Pay just ₹1',
      _ => 'Save ${_rupees(o['amount'])}',
    };

/// Coupon entry at checkout, the way food apps do it: one compact strip (best
/// coupon + APPLY, "View all") however many coupons there are. The full list
/// and the "enter code" field live in a sheet that scrolls on its own.
///
/// Lists what `GET /coupons/offers` returns for this platform: active, public
/// coupons with "Show as an offer to customers" on. APPLY always asks the
/// backend, and its reason for refusing is shown. The rules here only pick the
/// coupon on the strip.
///
/// Port of bmp_fe components/bookingComponent/CouponPicker.jsx. Keep the two
/// in step.
class CouponPicker extends StatefulWidget {
  const CouponPicker({super.key, required this.cart, required this.onApply, this.enabled = true});

  /// The pooja cart, to pick the coupon shown on the strip.
  final Json? cart;

  /// Applies the coupon to the cart. Returns why it was refused, or null once
  /// it is applied.
  final Future<String?> Function(Json coupon) onApply;

  /// False while partial payment is selected.
  final bool enabled;

  @override
  State<CouponPicker> createState() => _CouponPickerState();
}

class _CouponPickerState extends State<CouponPicker> {
  List<Json> _offers = const [];
  bool _applying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = obj((await BmpApi.couponOffers()).data);
      if (!mounted || intOf(d['statusCode']) != 200) return;
      setState(() => _offers = objList(d['body']).where(_isShowable).toList());
    } catch (_) {
      // Typing a code still works without the list.
    }
  }

  Future<void> _apply(Json offer) async {
    setState(() {
      _applying = true;
      _error = null;
    });
    String? refused;
    try {
      refused = await widget.onApply(offer);
    } catch (e) {
      refused = apiErrorMessage(e, _applyFailed);
    }
    if (!mounted) return;
    setState(() {
      _applying = false;
      _error = refused;
    });
  }

  void _openSheet() {
    setState(() => _error = null);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.gray50,
      barrierColor: Colors.black.withValues(alpha: .6),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _CouponSheet(offers: _offers, onApply: widget.onApply),
    );
  }

  @override
  Widget build(BuildContext context) {
    final best = widget.enabled ? _bestOffer(_offers, widget.cart) : null;
    final count = '${_offers.length} coupon${_offers.length == 1 ? '' : 's'}';
    return Opacity(
      opacity: widget.enabled ? 1 : .6,
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.gray200)),
        child: best == null ? _plainRow(count) : _bestRow(best, count),
      ),
    );
  }

  Widget _plainRow(String count) => InkWell(
        onTap: widget.enabled ? _openSheet : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            const Icon(LucideIcons.ticketPercent, size: 20, color: _maroon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Apply coupon', style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.gray800)),
                if (!widget.enabled || _offers.isNotEmpty)
                  Text(widget.enabled ? '$count available' : 'Not available with partial payment',
                      style: AppText.body(size: 12, color: AppColors.gray500)),
              ]),
            ),
            const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.gray500),
          ]),
        ),
      );

  Widget _bestRow(Json best, String count) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            const Icon(LucideIcons.ticketPercent, size: 20, color: _maroon),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: _headline(best)),
                  TextSpan(
                    text: ' with ${str(best['couponName'])}',
                    style: const TextStyle(fontWeight: FontWeight.w400, color: AppColors.gray600),
                  ),
                ]),
                style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.gray800, height: 1.43),
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              button: true,
              label: 'Apply coupon ${str(best['couponName'])}',
              excludeSemantics: true,
              onTap: _applying ? null : () => _apply(best),
              child: InkWell(
                onTap: _applying ? null : () => _apply(best),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: _maroon)),
                  child: Text(_applying ? 'APPLYING…' : 'APPLY', style: AppText.body(size: 12, weight: FontWeight.w700, color: _maroon)),
                ),
              ),
            ),
          ]),
        ),
        if (_error case final message?)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Semantics(
              liveRegion: true,
              child: Text(message, style: AppText.body(size: 12, color: AppColors.red600, height: 1.5)),
            ),
          ),
        const Divider(height: 1, color: AppColors.gray200),
        InkWell(
          onTap: _openSheet,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(_offers.length > 1 ? 'View all $count' : 'View details or enter a code',
                  style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.gray600)),
              const SizedBox(width: 4),
              const Icon(LucideIcons.chevronRight, size: 14, color: AppColors.gray600),
            ]),
          ),
        ),
      ]);
}

/// The code field on top, every coupon in a scrolling list below.
class _CouponSheet extends StatefulWidget {
  const _CouponSheet({required this.offers, required this.onApply});
  final List<Json> offers;
  final Future<String?> Function(Json coupon) onApply;

  @override
  State<_CouponSheet> createState() => _CouponSheetState();
}

class _CouponSheetState extends State<_CouponSheet> {
  static const _codeId = 'code';
  final _code = TextEditingController();

  /// An offer's id, or [_codeId].
  String? _applying;
  ({String id, String message})? _refusal;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(String id, Future<String?> Function() attempt) async {
    if (_applying != null) return;
    setState(() {
      _applying = id;
      _refusal = null;
    });
    String? refused;
    try {
      refused = await attempt();
    } catch (e) {
      refused = apiErrorMessage(e, _applyFailed);
    }
    if (!mounted) return;
    setState(() {
      _applying = null;
      _refusal = refused == null ? null : (id: id, message: refused);
    });
    if (refused == null && (ModalRoute.of(context)?.isCurrent ?? false)) Navigator.of(context).pop();
  }

  void _applyCode() {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    _run(_codeId, () async {
      final d = obj((await BmpApi.validateCoupon({'couponCode': code})).data);
      if (intOf(d['statusCode']) != 200) return apiMessage(d) ?? 'Invalid coupon code';
      return widget.onApply(obj(d['body']));
    });
  }

  @override
  Widget build(BuildContext context) {
    final offers = widget.offers;
    final canApplyCode = _applying == null && _code.text.trim().isNotEmpty;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * .85),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: AppColors.gray100))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text('Apply coupon', style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.gray800))),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  icon: const Icon(LucideIcons.x, size: 18, color: AppColors.gray500),
                ),
              ]),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _applyCode(),
                onChanged: (v) => setState(() {
                  final up = v.toUpperCase();
                  if (up != v) _code.value = _code.value.copyWith(text: up);
                }),
                style: AppText.body(size: 16, weight: FontWeight.w600, color: AppColors.gray800, letterSpacing: .4),
                decoration: InputDecoration(
                  hintText: 'Enter coupon code',
                  hintStyle: AppText.body(size: 14, color: AppColors.gray400),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.gray200)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _maroon)),
                  suffixIcon: TextButton(
                    onPressed: canApplyCode ? _applyCode : null,
                    child: Opacity(
                      opacity: canApplyCode ? 1 : .4,
                      child: Text(_applying == _codeId ? 'APPLYING…' : 'APPLY',
                          style: AppText.body(size: 12, weight: FontWeight.w700, color: _maroon)),
                    ),
                  ),
                ),
              ),
              if (_refusal case (id: _codeId, message: final message))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Semantics(liveRegion: true, child: Text(message, style: AppText.body(size: 12, color: AppColors.red600))),
                ),
            ]),
          ),
          if (offers.isNotEmpty)
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + media.viewPadding.bottom),
                itemCount: offers.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return Text('Available coupons (${offers.length})',
                        style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.gray600));
                  }
                  final o = offers[i - 1];
                  final id = str(o['_id']);
                  return _CouponCard(
                    key: ValueKey(id),
                    offer: o,
                    busy: _applying == id,
                    error: _refusal?.id == id ? _refusal!.message : null,
                    onApply: _applying == null ? () => _run(id, () => widget.onApply(o)) : null,
                  );
                },
              ),
            )
          else
            SizedBox(height: 24 + media.viewPadding.bottom),
        ]),
      ),
    );
  }
}

class _CouponCard extends StatefulWidget {
  const _CouponCard({super.key, required this.offer, required this.busy, required this.error, required this.onApply});
  final Json offer;
  final bool busy;
  final String? error;
  final VoidCallback? onApply;

  @override
  State<_CouponCard> createState() => _CouponCardState();
}

class _CouponCardState extends State<_CouponCard> with AutomaticKeepAliveClientMixin {
  bool _showTerms = false;

  /// Terms stay open while the list scrolls.
  @override
  bool get wantKeepAlive => _showTerms;

  /// The two lines on the ticket stub, e.g. `₹100` / `OFF`.
  (String, String) get _stub {
    final o = widget.offer;
    return switch (intOf(o['couponType'])) {
      _percentage => ('${str(o['amount'])}%', 'OFF'),
      _flatCart => ('₹1', 'ONLY'),
      _ => (_rupees(o['amount']), 'OFF'),
    };
  }

  /// Conditions worth seeing without opening the terms.
  String get _conditions {
    final o = widget.offer;
    final till = DateTime.tryParse(str(o['validTo']))?.toLocal();
    return [
      if (intOf(o['couponType']) == _percentage && numOf(o['maxDiscount']) > 0) 'Up to ${_rupees(o['maxDiscount'])}',
      if (numOf(o['minOrderAmount']) > 0) 'Min. booking ${_rupees(o['minOrderAmount'])}',
      if (till != null) 'Valid till ${DateFormat('d MMM yyyy').format(till)}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final o = widget.offer;
    final (value, unit) = _stub;
    final description = str(o['description']);
    final conditions = _conditions;
    final terms = str(o['terms']).split('\n').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 72,
            color: _maroon,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: AppText.body(size: 16, weight: FontWeight.w700, color: Colors.white, height: 1.25)),
              ),
              Text(unit, style: AppText.body(size: 10, weight: FontWeight.w600, color: Colors.white).copyWith(letterSpacing: 1)),
            ]),
          ),
          const CustomPaint(painter: _DashedLine(AppColors.gray300), child: SizedBox(width: 1)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: CustomPaint(
                        foregroundPainter: const _DashedBox(Color(0x807B1520)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: const Color(0xFFFFF1F2), borderRadius: BorderRadius.circular(6)),
                          child: Text(str(o['couponName']),
                              style: AppText.body(size: 12, weight: FontWeight.w700, color: _maroon).copyWith(letterSpacing: .3)),
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Apply coupon ${str(o['couponName'])}',
                    excludeSemantics: true,
                    onTap: widget.onApply,
                    child: InkWell(
                      onTap: widget.onApply,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
                        child: Opacity(
                          opacity: widget.onApply == null ? .4 : 1,
                          child: Text(widget.busy ? 'APPLYING…' : 'APPLY',
                              style: AppText.body(size: 12, weight: FontWeight.w700, color: _maroon)),
                        ),
                      ),
                    ),
                  ),
                ]),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(description, style: AppText.body(size: 12, color: AppColors.gray700, height: 1.5)),
                ],
                if (conditions.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(conditions, style: AppText.body(size: 11, color: AppColors.gray500, height: 1.45)),
                ],
                if (widget.error case final message?) ...[
                  const SizedBox(height: 6),
                  Semantics(
                    liveRegion: true,
                    child: Text(message, style: AppText.body(size: 12, color: AppColors.red600, height: 1.5)),
                  ),
                ],
                if (terms.isNotEmpty) ...[
                  Semantics(
                    button: true,
                    expanded: _showTerms,
                    child: InkWell(
                      onTap: () {
                        setState(() => _showTerms = !_showTerms);
                        updateKeepAlive();
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4, right: 8),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('Terms & Conditions', style: AppText.body(size: 11, weight: FontWeight.w600, color: AppColors.gray500)),
                          const SizedBox(width: 4),
                          AnimatedRotation(
                            turns: _showTerms ? .5 : 0,
                            duration: const Duration(milliseconds: 150),
                            child: const Icon(LucideIcons.chevronDown, size: 12, color: AppColors.gray500),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  if (_showTerms) ...[
                    const Divider(height: 9, color: AppColors.gray100),
                    for (final t in terms)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(
                            width: 4,
                            height: 4,
                            margin: const EdgeInsets.only(top: 6, right: 8),
                            decoration: const BoxDecoration(color: AppColors.gray400, shape: BoxShape.circle),
                          ),
                          Expanded(child: Text(t, style: AppText.body(size: 11, color: AppColors.gray600, height: 1.45))),
                        ]),
                      ),
                  ],
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// `border-l border-dashed`
class _DashedLine extends CustomPainter {
  const _DashedLine(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var y = 0.0; y < size.height; y += 6) {
      canvas.drawLine(Offset(.5, y), Offset(.5, (y + 3).clamp(0, size.height)), p);
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
}

/// `border border-dashed rounded-md`
class _DashedBox extends CustomPainter {
  const _DashedBox(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.5), const Radius.circular(6)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, d + 3), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => old.color != color;
}
