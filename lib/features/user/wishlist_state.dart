import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/bmp_api.dart';
import '../../core/state/app_state.dart';
import '../../core/storage/cookies.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/toast.dart';

/// Which poojas the signed-in user has saved: pooja id → wishlist entry id
/// (empty until the server has returned it). Loaded when the user signs in
/// and kept current by [WishlistNotifier.toggle], so every heart in the app
/// shows the same state.
final wishlistProvider = AsyncNotifierProvider<WishlistNotifier, Map<String, String>>(WishlistNotifier.new);

class WishlistNotifier extends AsyncNotifier<Map<String, String>> {
  static const _pageSize = 200;

  /// Shown whenever a pooja leaves the wishlist (heart or Wishlist page).
  static const removedMessage = 'Removed the item from wishlist';

  @override
  Future<Map<String, String>> build() async {
    // Reload when the user signs in or out.
    ref.watch(authProvider);
    return _fetch();
  }

  /// The pooja a wishlist entry points at (`pooja` is a one-item list).
  static String poojaIdOf(Json entry) =>
      strOrNull(entry['poojaId']) ?? str(pick(entry, ['pooja', 0, '_id']) ?? pick(entry, ['pooja', '_id']));

  static bool get _signedIn => (Cookies.get('accessToken') ?? '').isNotEmpty;

  Future<Map<String, String>> _fetch() async {
    if (!_signedIn) return {};
    try {
      final r = await BmpApi.wishlist(1, _pageSize);
      final d = obj(r.data);
      if (r.statusCode == 200 && intOf(d['statusCode']) == 200) {
        return {
          for (final w in objList(d['body']))
            if (poojaIdOf(w).isNotEmpty) poojaIdOf(w): str(w['_id']),
        };
      }
      // BMP_BE answers an empty wishlist with HTTP 200 and
      // {statusCode: 400, message: "No Items in Wishlist"}.
      if (r.statusCode == 200) return {};
    } catch (_) {}
    // Offline / server error: keep what we knew.
    return state.value ?? {};
  }

  bool isSaved(String poojaId) => state.value?.containsKey(poojaId) ?? false;

  /// Adds the pooja, or removes it when it is already saved.
  Future<void> toggle(Json pooja) => isSaved(str(pooja['_id'])) ? remove(str(pooja['_id'])) : add(pooja);

  Future<void> add(Json pooja) async {
    if (!_signedIn) {
      Toast.show('You are not logged in. Please login to add items to wishlist ');
      return;
    }
    final id = str(pooja['_id']);
    final before = state.value ?? {};
    state = AsyncData({...before, id: ''});
    try {
      final r = await BmpApi.addToWishlist({'poojaId': pooja['_id']});
      final d = obj(r.data);
      if (r.statusCode == 201 && intOf(d['statusCode']) == 200) {
        Toast.success(strOrNull(d['message']) ?? 'Added to wishlist');
        // Picks up the new entry's id, needed to remove it again.
        state = AsyncData(await _fetch());
        if (!isSaved(id)) state = AsyncData({...?state.value, id: ''});
      } else {
        state = AsyncData(before);
        Toast.show(str(d['error']));
      }
    } catch (_) {
      state = AsyncData(before);
      Toast.error('Error fetching wishlist API');
    }
  }

  Future<void> remove(String poojaId) async {
    var before = state.value ?? {};
    var entryId = before[poojaId] ?? '';
    if (entryId.isEmpty) {
      before = await _fetch();
      entryId = before[poojaId] ?? '';
    }
    if (entryId.isEmpty) return;
    state = AsyncData({...before}..remove(poojaId));
    try {
      final r = await BmpApi.removeWishlist(entryId);
      final d = obj(r.data);
      if (r.statusCode == 200 && intOf(d['statusCode']) == 200) {
        // Our own wording: the server says "Deleted the Item from Wishlist".
        Toast.success(removedMessage);
      } else {
        state = AsyncData(before);
        Toast.show(str(d['error']));
      }
    } catch (_) {
      state = AsyncData(before);
      Toast.error('Could not remove from wishlist');
    }
  }
}

/// The heart on pooja cards and the pooja gallery. Saved poojas show a
/// filled red heart inside a shimmering gold ring; tapping toggles.
class WishlistHeartButton extends ConsumerStatefulWidget {
  const WishlistHeartButton({super.key, required this.pooja, this.size = 32, this.iconSize = 16});
  final Json pooja;
  final double size;
  final double iconSize;

  @override
  ConsumerState<WishlistHeartButton> createState() => _WishlistHeartButtonState();
}

class _WishlistHeartButtonState extends ConsumerState<WishlistHeartButton> with TickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final AnimationController _shine = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void dispose() {
    _pop.dispose();
    _shine.dispose();
    super.dispose();
  }

  void _syncShine(bool saved) {
    if (saved && !reduceMotion(context)) {
      if (!_shine.isAnimating) _shine.repeat();
    } else {
      _shine.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = str(widget.pooja['_id']);
    final saved = ref.watch(wishlistProvider.select((s) => s.value?.containsKey(id) ?? false));
    _syncShine(saved);
    final ring = widget.size * .08;

    return Semantics(
      button: true,
      selected: saved,
      label: saved ? 'Remove from wishlist' : 'Add to wishlist',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!reduceMotion(context)) _pop.forward(from: 0);
          ref.read(wishlistProvider.notifier).toggle(widget.pooja);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              const BoxShadow(color: Color(0x26000000), blurRadius: 6, offset: Offset(0, 2)),
              if (saved) const BoxShadow(color: Color(0x80F5C542), blurRadius: 10, spreadRadius: 1),
            ],
          ),
          child: CustomPaint(
            painter: saved ? _GoldRingPainter(_shine, width: ring) : null,
            child: Padding(
              padding: EdgeInsets.all(saved ? ring : 0),
              child: Container(
                alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xF2FFFFFF)),
                child: ScaleTransition(
                  scale: TweenSequence([
                    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 40),
                    TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0), weight: 60),
                  ]).animate(CurvedAnimation(parent: _pop, curve: Curves.easeOut)),
                  child: Icon(
                    saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: widget.iconSize + 1,
                    color: saved ? AppColors.red600 : AppColors.bluntRed,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A gold ring whose highlight sweeps around the circle.
class _GoldRingPainter extends CustomPainter {
  _GoldRingPainter(this.shine, {required this.width}) : super(repaint: shine);
  final Animation<double> shine;
  final double width;

  static const _gold = [
    Color(0xFFB8860B),
    Color(0xFFE6B422),
    Color(0xFFFFF3B0),
    Color(0xFFF5C542),
    Color(0xFFB8860B),
    Color(0xFFD4A017),
    Color(0xFFB8860B),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..shader = SweepGradient(colors: _gold, transform: GradientRotation(shine.value * 2 * math.pi)).createShader(rect);
    canvas.drawCircle(rect.center, size.shortestSide / 2 - width / 2, paint);
  }

  @override
  bool shouldRepaint(_GoldRingPainter old) => old.width != width || old.shine != shine;
}
