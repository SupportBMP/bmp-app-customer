import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api/api_client.dart';
import '../../core/api/bmp_api.dart';
import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/json.dart';
import '../../core/utils/launch.dart';
import '../../core/widgets/site_image.dart';
import '../../core/widgets/ui.dart';
import 'rating_models.dart';
import 'rating_widgets.dart';

/// True while a rating sheet is open, so the automatic prompt never stacks a
/// second one (e.g. push tap + app-open check at the same time).
bool ratingSheetOpen = false;

/// Opens the rating sheet for [orderId]. Resolves to the saved rating, or
/// null when closed without rating. For automatic prompts ([RatingSource.isPrompt])
/// closing counts as "Not now" (BMP_BE snoozes 24h, stops after 3).
Future<OrderRating?> showRatingSheet(
  BuildContext context, {
  required String orderId,
  required RatingSource source,
  RatingContext? initial,
}) async {
  if (ratingSheetOpen) return null;
  ratingSheetOpen = true;
  final outcome = _Outcome();
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .5),
      builder: (_) => _RatingSheet(orderId: orderId, source: source, initial: initial, outcome: outcome),
    );
  } finally {
    ratingSheetOpen = false;
  }
  if (outcome.saved == null && outcome.formShown && source.isPrompt) {
    RatingAnalytics.log('rating_dismissed', orderId: orderId, source: source);
    unawaited(BmpApi.dismissOrderReview(orderId).then<void>((_) {}, onError: (Object e) => debugPrint('[rating] dismiss failed: $e')));
  }
  return outcome.saved;
}

class _Outcome {
  OrderRating? saved;
  bool formShown = false;
}

enum _Stage { loading, loadFailed, form, rated, thanks }

class _RatingSheet extends StatefulWidget {
  const _RatingSheet({required this.orderId, required this.source, this.initial, required this.outcome});
  final String orderId;
  final RatingSource source;
  final RatingContext? initial;
  final _Outcome outcome;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  static const _maxComment = 500;

  _Stage _stage = _Stage.loading;
  RatingContext? _ctx;
  OrderRating? _saved;
  String? _loadError;

  int? _pandit;
  int? _pooja;
  final Set<String> _tags = {};
  final _comment = TextEditingController();

  bool _submitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _comment.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    // Also reset here: the route can go away without its Future completing.
    ratingSheetOpen = false;
    _comment.dispose();
    super.dispose();
  }

  /// Always asks BMP_BE: it may already be rated on another device.
  Future<void> _load() async {
    setState(() {
      _stage = _Stage.loading;
      _loadError = null;
    });
    try {
      final d = obj((await BmpApi.orderReview(widget.orderId)).data);
      if (intOf(d['statusCode']) != 200) {
        setState(() {
          _loadError = strOrNull(d['message']) ?? 'Could not open the rating.';
          _stage = _Stage.loadFailed;
        });
        return;
      }
      final body = obj(d['body']);
      final ctx = RatingContext.fromJson(obj(body['context']));
      final review = OrderRating.fromJson(body['review']);
      if (!mounted) return;
      setState(() {
        _ctx = ctx;
        _saved = review;
        _stage = review != null ? _Stage.rated : _Stage.form;
      });
      if (review == null) _onFormShown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = apiErrorMessage(e, 'No connection. Please try again.');
        _stage = _Stage.loadFailed;
      });
    }
  }

  void _onFormShown() {
    widget.outcome.formShown = true;
    RatingAnalytics.log('rating_prompt_shown', orderId: widget.orderId, source: widget.source);
  }

  bool get _showPandit => _ctx?.panditAvailable ?? false;

  /// The rating the tags follow and Submit waits for.
  int? get _primary => _showPandit ? _pandit : _pooja;

  bool get _canSubmit => _primary != null && !_submitting && _comment.text.length <= _maxComment;

  void _setPrimary(int stars) {
    final before = _primary;
    setState(() {
      if (_showPandit) {
        _pandit = stars;
      } else {
        _pooja = stars;
      }
      // Moving between 1–3 and 4–5 swaps the tag list.
      if (before != null && (before >= 4) != (stars >= 4)) _tags.clear();
    });
    HapticFeedback.selectionClick();
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    final tags = _tags.where(tagsForRating(_primary!).contains).toList();
    final data = <String, dynamic>{
      if (_showPandit) 'panditRating': _pandit,
      'poojaRating': ?_pooja,
      'tags': tags,
      if (_comment.text.trim().isNotEmpty) 'comment': _comment.text.trim(),
      'source': widget.source.code,
    };
    try {
      final d = obj((await BmpApi.submitOrderReview(widget.orderId, data).timeout(const Duration(seconds: 25))).data);
      if (intOf(d['statusCode']) != 200) {
        throw _SubmitRefused(apiMessage(d) ?? 'Could not save your rating.');
      }
      final saved =
          OrderRating.fromJson(pick(d, ['body', 'review'])) ??
          OrderRating(panditRating: _pandit, poojaRating: _pooja, tags: tags, comment: _comment.text.trim());
      widget.outcome.saved = saved;
      RatingAnalytics.log(
        'rating_submitted',
        orderId: widget.orderId,
        source: widget.source,
        stars: saved.primary,
        tagCount: saved.tags.length,
      );
      if (!mounted) return;
      setState(() {
        _saved = saved;
        _submitting = false;
        _stage = _Stage.thanks;
      });
    } catch (e) {
      // Keep everything entered; Retry sends the same rating again. BMP_BE
      // returns the saved review if the first attempt did get through.
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = switch (e) {
          _SubmitRefused(:final message) => message,
          TimeoutException() => 'This is taking too long. Check your connection and retry.',
          DioException() => apiErrorMessage(e, 'No connection. Check your internet and retry.'),
          _ => 'Something went wrong. Please retry.',
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !_submitting,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .92),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(color: AppColors.gray300, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  ...switch (_stage) {
                    _Stage.loading => [const SizedBox(height: 120, child: Center(child: AppSpinner(size: 36)))],
                    _Stage.loadFailed => _loadFailed(),
                    _Stage.form => _form(),
                    _Stage.rated => _rated(),
                    _Stage.thanks => _thanks(),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final c = _ctx!;
    final when = [c.bookingDate, c.bookingTimeSlot].where((s) => s.isNotEmpty).join(' · ');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(10)),
          child: SiteImage(c.poojaImage ?? '/images/aigenerated/Deities.jpeg'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.poojaName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.poppins(size: 16, weight: FontWeight.w600, color: AppColors.gray900, height: 1.3),
              ),
              if (when.isNotEmpty) ...[const SizedBox(height: 2), Text(when, style: AppText.poppins(size: 12, color: AppColors.gray500))],
              if (c.panditAvailable) ...[
                const SizedBox(height: 2),
                Text(
                  'Pandit Ji: ${c.panditName}',
                  style: AppText.poppins(size: 12, weight: FontWeight.w500, color: AppColors.gray700),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _loadFailed() => [
    const SizedBox(height: 12),
    Text(
      _loadError ?? 'Could not open the rating.',
      textAlign: TextAlign.center,
      style: AppText.poppins(size: 14, color: AppColors.gray700),
    ),
    const SizedBox(height: 16),
    RatingButton(label: 'Retry', onTap: _load),
    const SizedBox(height: 8),
  ];

  List<Widget> _form() {
    final primary = _primary;
    final commentLen = _comment.text.length;
    return [
      _header(),
      const SizedBox(height: 20),
      if (_showPandit) ...[
        _question('How was Pandit Ji?'),
        StarPicker(value: _pandit, onChanged: _submitting ? null : _setPrimary, semanticsPrefix: 'Pandit Ji rating'),
        const SizedBox(height: 16),
        _question('Overall pooja experience', optional: true),
        StarPicker(value: _pooja, onChanged: _submitting ? null : (v) => setState(() => _pooja = v), semanticsPrefix: 'Pooja rating'),
      ] else ...[
        _question('How was your pooja?'),
        StarPicker(value: _pooja, onChanged: _submitting ? null : _setPrimary, semanticsPrefix: 'Pooja rating'),
      ],
      if (primary != null) ...[
        const SizedBox(height: 16),
        Text(
          primary >= 4 ? 'What went well?' : 'What went wrong?',
          style: AppText.poppins(size: 13, weight: FontWeight.w500, color: AppColors.gray700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in tagsForRating(primary))
              RatingTagChip(
                label: ratingTagLabels[t] ?? t,
                selected: _tags.contains(t),
                onTap: _submitting ? null : () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _comment,
          enabled: !_submitting,
          minLines: 2,
          maxLines: 4,
          maxLength: _maxComment,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          textCapitalization: TextCapitalization.sentences,
          style: AppText.poppins(size: 14),
          decoration: InputDecoration(
            hintText: 'Anything else? (optional)',
            hintStyle: AppText.poppins(size: 13, color: AppColors.gray400),
            counterText: '$commentLen/$_maxComment',
            counterStyle: AppText.poppins(size: 11, color: AppColors.gray500),
            contentPadding: const EdgeInsets.all(12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.gray200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.bluntRed),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.gray100),
            ),
          ),
        ),
      ],
      if (_submitError != null) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.red50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.red100),
          ),
          child: Row(
            children: [
              const Icon(Icons.wifi_off_rounded, size: 18, color: AppColors.red600),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_submitError!, style: AppText.poppins(size: 12, color: AppColors.red700)),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      RatingButton(label: _submitError != null ? 'Retry' : 'Submit', loading: _submitting, onTap: _canSubmit ? _submit : null),
      if (widget.source.isPrompt)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).maybePop(),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: Text(
              'Not now',
              style: AppText.poppins(size: 14, weight: FontWeight.w500, color: AppColors.gray500),
            ),
          ),
        ),
    ];
  }

  Widget _question(String text, {bool optional = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: text,
            style: AppText.poppins(size: 15, weight: FontWeight.w600, color: AppColors.gray900),
          ),
          if (optional)
            TextSpan(
              text: '  (optional)',
              style: AppText.poppins(size: 12, color: AppColors.gray400),
            ),
        ],
      ),
    ),
  );

  List<Widget> _rated() => [
    _header(),
    const SizedBox(height: 16),
    Text(
      'Your rating',
      style: AppText.poppins(size: 15, weight: FontWeight.w600, color: AppColors.gray900),
    ),
    const SizedBox(height: 8),
    OrderRatingSummary(rating: _saved!, panditName: _ctx?.panditName),
    const SizedBox(height: 20),
    RatingButton(label: 'Close', onTap: () => Navigator.of(context).maybePop()),
  ];

  List<Widget> _thanks() {
    final low = _saved?.isLow ?? false;
    return [
      const SizedBox(height: 4),
      Center(
        child: Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(color: AppColors.green100, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, size: 36, color: AppColors.green600),
        ),
      ),
      const SizedBox(height: 16),
      Text(
        'Thank you for your feedback 🙏',
        textAlign: TextAlign.center,
        style: AppText.poppins(size: 18, weight: FontWeight.w600, color: AppColors.gray900),
      ),
      const SizedBox(height: 6),
      Text(
        low ? 'We are sorry your pooja did not go well. Our team will contact you.' : 'It helps us keep every pooja right.',
        textAlign: TextAlign.center,
        style: AppText.poppins(size: 13, color: AppColors.gray600, height: 1.5),
      ),
      const SizedBox(height: 20),
      if (low) ...[
        RatingButton(
          label: 'Contact support',
          icon: Icons.chat_outlined,
          onTap: () => openWhatsApp('Hi, I need help with my pooja order ${widget.orderId}', AppConfig.whatsappNumber),
        ),
        const SizedBox(height: 10),
      ],
      // Shown for every rating; no reward is offered for it.
      RatingButton(
        label: 'Review us on Google',
        outlined: true,
        icon: Icons.star_outline_rounded,
        onTap: () {
          RatingAnalytics.log('google_review_tapped', orderId: widget.orderId, source: widget.source);
          openExternal(googleReviewUrl);
        },
      ),
      const SizedBox(height: 4),
      TextButton(
        onPressed: () => Navigator.of(context).maybePop(),
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        child: Text(
          'Done',
          style: AppText.poppins(size: 14, weight: FontWeight.w500, color: AppColors.gray600),
        ),
      ),
    ];
  }
}

class _SubmitRefused implements Exception {
  const _SubmitRefused(this.message);
  final String message;
}
