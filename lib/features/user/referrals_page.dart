import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/api/bmp_api.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/json.dart';
import '../../core/utils/launch.dart';
import '../../core/widgets/toast.dart';
import '../../core/widgets/ui.dart';
import 'profile_page.dart';

/// pages/user/referrals.jsx — My Referrals + My Rewards (BMP-30).
class ReferralsPage extends StatefulWidget {
  const ReferralsPage({super.key});

  @override
  State<ReferralsPage> createState() => _ReferralsPageState();
}

String _fmtDate(dynamic v) {
  final s = strOrNull(v);
  if (s == null) return '—';
  final d = DateTime.tryParse(s);
  if (d == null) return '—';
  // Customer-facing dates are IST.
  final ist = d.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateFormat('d MMM yyyy').format(ist);
}

String _inr(num n) => NumberFormat.decimalPattern('en_IN').format(n);

const _statusLabels = {
  'active': 'Active',
  'completed': 'Completed',
  'issued': 'Available',
  'pending': 'Pending',
  'redeemed': 'Redeemed',
  'expired': 'Expired',
  'cancelled': 'Cancelled',
  'invalidated': 'Invalidated',
  'inactive': 'Inactive',
  'not_generated': 'Not generated',
};

(Color, Color, Color) _statusColors(String s) => switch (s) {
      'active' || 'completed' || 'issued' => (AppColors.green50, AppColors.green700, AppColors.green100),
      'pending' => (AppColors.amber50, AppColors.amber700, AppColors.amber100),
      'redeemed' => (AppColors.blue50, AppColors.blue700, AppColors.blue100),
      'cancelled' || 'invalidated' => (AppColors.red50, AppColors.red700, AppColors.red100),
      _ => (AppColors.gray100, AppColors.gray600, AppColors.gray200),
    };

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = _statusColors(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999), border: Border.all(color: border)),
      child: Text(_statusLabels[status] ?? status, style: AppText.poppins(size: 11, weight: FontWeight.w600, color: fg)),
    );
  }
}

Future<void> _copy(String text, String label) async {
  await Clipboard.setData(ClipboardData(text: text));
  Toast.success(label);
}

BoxDecoration _card() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.gray200),
    );

class _ReferralsPageState extends State<ReferralsPage> {
  Json? _data;
  bool _loading = true;
  bool _error = false;
  String _tab = 'history';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final r = await BmpApi.myReferrals();
      final d = obj(r.data);
      if (str(d['status']) == 'success') {
        _data = obj(d['body']);
      } else {
        _error = true;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        if (mounted) ProviderScope.containerOf(context).read(authProvider.notifier).logout();
        return;
      }
      _error = true;
      Toast.error(apiErrorMessage(e, 'Could not load your referrals.'));
    } catch (_) {
      _error = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _share(Json code) async {
    final msg = str(code['shareMessage']);
    try {
      await SharePlus.instance.share(ShareParams(text: msg, subject: 'BookMyPooja referral'));
    } catch (_) {
      await _copy(msg, 'Share message copied');
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return UserShell(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: Text('My Referrals', style: AppText.poppins(size: 20, weight: FontWeight.w600, color: AppColors.gray900))),
        IconButton(
          onPressed: _loading ? null : _load,
          tooltip: 'Refresh',
          icon: const Icon(LucideIcons.refreshCw, size: 18, color: AppColors.gray500),
        ),
      ]),
      const SizedBox(height: 12),
      if (_loading && data == null)
        const SizedBox(height: 300, child: Center(child: AppSpinner(size: 32)))
      else if (_error && data == null)
        _errorBox()
      else if (data != null)
        ..._content(data),
      const SizedBox(height: 32),
    ]);
  }

  Widget _errorBox() => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.red50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.red100),
        ),
        child: Column(children: [
          const Icon(LucideIcons.circleAlert, color: AppColors.red500),
          const SizedBox(height: 8),
          Text('Could not load your referrals.', style: AppText.poppins(size: 14, color: AppColors.red700)),
          const SizedBox(height: 12),
          AppButton(onPressed: _load, label: 'Try again', size: BtnSize.sm, background: AppColors.bluntRed),
        ]),
      );

  List<Widget> _content(Json data) {
    final program = obj(data['program']);
    final code = data['referralCode'] is Map ? obj(data['referralCode']) : null;
    final stats = obj(data['stats']);
    final history = objList(data['history']);
    final rewards = objList(data['rewards']);
    final canShare = code != null && str(code['status']) == 'active';
    const gap = SizedBox(height: 20);

    return [
      // Program pitch
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [Color(0xFF8A1C23), Color(0xFFB4343C)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(LucideIcons.gift, size: 16, color: Colors.white),
            const SizedBox(width: 8),
            Text('Refer & Earn', style: AppText.poppins(size: 14, weight: FontWeight.w600, color: Colors.white.withValues(alpha: .9))),
          ]),
          const SizedBox(height: 8),
          Text(
            strOrNull(program['refereeRewardText']) != null
                ? 'Friends get ${program['refereeRewardText']} on their Pooja booking. You get ${program['referrerRewardText']} when their Pooja is completed.'
                : 'Share BookMyPooja with friends and family.',
            style: AppText.poppins(size: 18, weight: FontWeight.w600, color: Colors.white, height: 1.35),
          ),
          if (!boolOf(program['isOpen'])) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .15), borderRadius: BorderRadius.circular(8)),
              child: Text(
                'The referral program is paused right now. Rewards you already earned stay valid until they expire.',
                style: AppText.poppins(size: 12, color: Colors.white),
              ),
            ),
          ],
        ]),
      ),
      gap,

      // Code
      if (code != null)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: _card(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('Your referral code', style: AppText.poppins(size: 14, weight: FontWeight.w500, color: AppColors.gray500))),
              _StatusChip(str(code['status'])),
            ]),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
              decoration: BoxDecoration(
                color: AppColors.red50.withValues(alpha: .4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.bluntRed.withValues(alpha: .4), width: 2),
              ),
              child: Row(children: [
                Expanded(
                  child: SelectableText(
                    str(code['code']),
                    style: AppText.poppins(size: 24, weight: FontWeight.w700, color: AppColors.bluntRed).copyWith(letterSpacing: 3, fontFamily: 'monospace'),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy code',
                  onPressed: () => _copy(str(code['code']), 'Code copied'),
                  icon: const Icon(LucideIcons.copy, size: 18, color: AppColors.bluntRed),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Text('${str(code['status']) == 'active' ? 'Valid till' : 'Expired on'} ${_fmtDate(code['expiresAt'])}',
                style: AppText.poppins(size: 12, color: AppColors.gray500)),
            if (strOrNull(code['statusNote']) != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: AppColors.amber50, borderRadius: BorderRadius.circular(8)),
                child: Text(str(code['statusNote']), style: AppText.poppins(size: 12, color: AppColors.amber800)),
              ),
            ],
            if (canShare) ...[
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: _ActionButton(
                    icon: LucideIcons.messageCircle,
                    label: 'WhatsApp',
                    color: AppColors.whatsappBrand,
                    onTap: () => openExternal(str(code['whatsappUrl'])),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionButton(icon: LucideIcons.share2, label: 'Share', color: AppColors.bluntRed, onTap: () => _share(code)),
                ),
              ]),
            ],
          ]),
        )
      else
        Container(
          padding: const EdgeInsets.all(20),
          decoration: _card(),
          child: Column(children: [
            const Icon(LucideIcons.ticket, color: AppColors.bluntRed),
            const SizedBox(height: 8),
            Text(str(data['eligibilityNote']), textAlign: TextAlign.center, style: AppText.poppins(size: 14, color: AppColors.gray700)),
            const SizedBox(height: 16),
            AppButton(onPressed: () => context.go('/'), label: 'Book a Pooja', size: BtnSize.sm, background: AppColors.bluntRed),
          ]),
        ),
      gap,

      // Stats
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.1,
        children: [
          _Stat(LucideIcons.users, 'Total referrals', '${intOf(stats['totalReferrals'])}'),
          _Stat(LucideIcons.circleCheck, 'Successful', '${intOf(stats['successfulReferrals'])}'),
          _Stat(LucideIcons.clock, 'Pending', '${intOf(stats['pendingReferrals'])}'),
          _Stat(LucideIcons.gift, 'Rewards earned', '${intOf(stats['totalRewardsEarned'])}'),
          _Stat(LucideIcons.ticket, 'Available', '${intOf(stats['availableRewards'])}'),
          _Stat(LucideIcons.circleCheck, 'Redeemed', '${intOf(stats['redeemedRewards'])}'),
          _Stat(LucideIcons.clock, 'Expired', '${intOf(stats['expiredRewards'])}'),
          _Stat(LucideIcons.gift, 'Fixed rewards (₹)', _inr(numOf(stats['totalRewardValue']))),
        ],
      ),
      gap,

      // Tabs
      Container(
        decoration: _card(),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            for (final t in [('history', 'Referral history (${history.length})'), ('rewards', 'My rewards (${rewards.length})')])
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _tab = t.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: _tab == t.$1 ? AppColors.bluntRed : AppColors.gray200, width: _tab == t.$1 ? 2 : 1),
                      ),
                    ),
                    child: Text(t.$2,
                        textAlign: TextAlign.center,
                        style: AppText.poppins(size: 13, weight: FontWeight.w600, color: _tab == t.$1 ? AppColors.bluntRed : AppColors.gray500)),
                  ),
                ),
              ),
          ]),
          if (_tab == 'history') ...[
            if (history.isEmpty) _empty('No referrals yet. Share your code to get started.'),
            for (final (i, h) in history.indexed) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.gray100),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(str(h['referee']), style: AppText.poppins(size: 14, weight: FontWeight.w600, color: AppColors.gray900)),
                      Text('Used your code on ${_fmtDate(h['referralDate'])}', style: AppText.poppins(size: 12, color: AppColors.gray500)),
                      const SizedBox(height: 6),
                      Row(children: [
                        Text('Booking ', style: AppText.poppins(size: 12, color: AppColors.gray500)),
                        _StatusChip(str(h['bookingStatus'])),
                      ]),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    _StatusChip(str(h['rewardStatus'])),
                    if (strOrNull(h['rewardText']) != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(str(h['rewardText']), style: AppText.poppins(size: 12, weight: FontWeight.w500, color: AppColors.gray700)),
                      ),
                  ]),
                ]),
              ),
            ],
          ],
          if (_tab == 'rewards') ...[
            if (rewards.isEmpty) _empty('You earn a reward each time a friend completes a Pooja booked with your code.'),
            for (final (i, r) in rewards.indexed) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.gray100),
              Padding(padding: const EdgeInsets.all(16), child: _rewardRow(r)),
            ],
          ],
        ]),
      ),
      gap,

      // How it works
      Container(
        padding: const EdgeInsets.all(20),
        decoration: _card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('How it works', style: AppText.poppins(size: 14, weight: FontWeight.w600, color: AppColors.gray900)),
          const SizedBox(height: 12),
          for (final line in const [
            '1. Share your code with friends and family.',
            '2. They enter it in the coupon box when booking a Pooja and get their discount.',
            '3. Once their Pooja is completed, you get a reward coupon for your next booking.',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(line, style: AppText.poppins(size: 14, color: AppColors.gray600)),
            ),
          const SizedBox(height: 4),
          Text(
            '${numOf(program['minimumBookingAmount']) > 0 ? 'Valid on bookings of ₹${_inr(numOf(program['minimumBookingAmount']))} or more. ' : ''}'
            'One referral code per customer account. Rewards can be used once, one per booking.',
            style: AppText.poppins(size: 12, color: AppColors.gray400),
          ),
        ]),
      ),
    ];
  }

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center, style: AppText.poppins(size: 14, color: AppColors.gray500)),
      );

  Widget _rewardRow(Json r) {
    final status = str(r['status']);
    final saved = numOf(r['redeemedDiscount']);
    final when = status == 'redeemed'
        ? 'Redeemed ${_fmtDate(r['redeemedAt'])}${saved > 0 ? ' (₹${_inr(saved)} saved)' : ''}'
        : '${status == 'expired' ? 'Expired' : 'Expires'} ${_fmtDate(r['expiresAt'])}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(str(r['discountText']), style: AppText.poppins(size: 14, weight: FontWeight.w600, color: AppColors.gray900)),
            if (strOrNull(r['couponCode']) != null) ...[
              const SizedBox(height: 4),
              InkWell(
                onTap: () => _copy(str(r['couponCode']), 'Coupon code copied'),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.gray100, borderRadius: BorderRadius.circular(6)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(str(r['couponCode']),
                        style: AppText.poppins(size: 12, weight: FontWeight.w600, color: AppColors.gray800).copyWith(fontFamily: 'monospace')),
                    const SizedBox(width: 6),
                    const Icon(LucideIcons.copy, size: 12, color: AppColors.gray800),
                  ]),
                ),
              ),
            ],
          ]),
        ),
        _StatusChip(status),
      ]),
      const SizedBox(height: 8),
      Text('Earned ${_fmtDate(r['issuedAt'])} · $when', style: AppText.poppins(size: 12, color: AppColors.gray500)),
      if (status == 'issued')
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Apply this code in the coupon box at checkout.', style: AppText.poppins(size: 12, color: AppColors.gray500)),
        ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.gray200)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Row(children: [
            Icon(icon, size: 13, color: AppColors.gray500),
            const SizedBox(width: 6),
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: AppText.poppins(size: 12, color: AppColors.gray500))),
          ]),
          const SizedBox(height: 4),
          Text(value, style: AppText.poppins(size: 20, weight: FontWeight.w600, color: AppColors.gray900)),
        ]),
      );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 8),
              Text(label, style: AppText.poppins(size: 14, weight: FontWeight.w600, color: Colors.white)),
            ]),
          ),
        ),
      );
}
