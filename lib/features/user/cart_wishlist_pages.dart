import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/bmp_api.dart';
import '../../core/utils/launch.dart';
import '../../core/state/app_state.dart';
import '../../core/storage/cookies.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/format.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/site/user_menu.dart';
import '../../core/widgets/site_image.dart';
import '../../core/widgets/toast.dart';
import '../../core/widgets/ui.dart';
import '../address/address_widgets.dart';
import '../pooja/listing_widgets.dart';
import '../pooja/pooja_detail_page.dart';
import 'wishlist_empty_state.dart';
import 'profile_page.dart';
import 'wishlist_state.dart';

String _poojaPath(String slug) =>
    '/${Cookies.get('language_name')?.toLowerCase()}/${Cookies.get('location_name')?.toLowerCase()}/pooja/$slug';

// ---------------------------------------------------------------------------
// pages/user/cart.jsx (pooja cart only — the temple cart is out of scope)
// ---------------------------------------------------------------------------

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  static const _perPage = 6;
  List<Json> _carts = [];
  int _total = 0;
  int _page = 1;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch({bool showLoader = true}) async {
    if (showLoader) {
      setState(() {
        _carts = [];
        _total = 0;
        _loading = true;
      });
    }
    try {
      final r = await BmpApi.userCart(_page, _perPage);
      final d = obj(r.data);
      if (r.statusCode == 200 && intOf(d['statusCode']) == 200) {
        _carts = objList(d['body']);
        _total = intOf(d['totalCount']);
      } else if (r.statusCode != 200) {
        Toast.error(strOrNull(d['error']) ?? 'Network error occurred');
      }
    } catch (e) {
      Toast.error('An unexpected error occurred');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _delete(String cartId) async {
    if (Cookies.get('accessToken') == null) {
      goLogin(context);
      return;
    }
    setState(() {
      _carts = _carts.where((c) => str(c['_id']) != cartId).toList();
      _total = (_total - 1).clamp(0, 1 << 30);
    });
    try {
      final r = await BmpApi.removeCartItem(cartId);
      final d = obj(r.data);
      if (r.statusCode == 200 && intOf(d['statusCode']) == 200) {
        Toast.success('Cart item deleted successfully');
      } else {
        Toast.show(str(d['error']));
      }
    } catch (e) {
      Toast.show('Error deleting cart item $e');
    }
    await _fetch(showLoader: false);
  }

  @override
  Widget build(BuildContext context) {
    final nPages = (_total / _perPage).ceil();
    return UserShell(padding: const EdgeInsets.fromLTRB(32 + 24, 40, 32 + 24, 16), children: [
      if (_loading)
        const AppSpinner()
      else ...[
        Text('My Cart ($_total Items)', style: AppText.poppins(weight: FontWeight.w500, color: AppColors.defaultText, height: 1.5)),
        const SizedBox(height: 16),
        AppSelectField<String>(
          value: 'pooja',
          options: const ['pooja'],
          labelOf: (_) => 'Pooja Items Cart',
          radius: 8,
          borderColor: AppColors.bluntRed,
          textStyle: AppText.poppins(size: 14, weight: FontWeight.w500, color: Colors.black),
          onChanged: (_) {},
        ),
        if (_carts.isNotEmpty)
          PaginationBar(
            nPages: nPages,
            currentPage: _page,
            onPageChange: (p) {
              _page = p;
              _fetch();
            },
          ),
        if (_carts.isNotEmpty)
          for (final c in _carts)
            _CartCard(
              cart: c,
              onDelete: () async {
                final ok = await confirmDelete(context, 'Remove Item', 'Are you sure you want to remove this item from your cart?');
                if (ok == true) _delete(str(c['_id']));
              },
              onBook: () => context.push('/booking/${str(c['_id'])}'),
            )
        else
          Padding(
            padding: const EdgeInsets.only(top: 80),
            child: Column(children: [
              Text('No Items found in cart', style: AppText.poppins(size: 20, weight: FontWeight.w500, color: AppColors.red600, height: 1)),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () => context.push('/${Cookies.get('language_name')}/${Cookies.get('location_name')}/pooja'),
                child: Text.rich(
                  const TextSpan(children: [
                    TextSpan(text: 'Kindly explore '),
                    TextSpan(text: 'POOJA SERVICES', style: TextStyle(color: AppColors.bluntRed, fontWeight: FontWeight.w700)),
                  ]),
                  textAlign: TextAlign.center,
                  style: AppText.poppins(size: 20, weight: FontWeight.w500, color: AppColors.red600),
                ),
              ),
            ]),
          ),
      ],
    ]);
  }
}

class _CartCard extends StatelessWidget {
  const _CartCard({required this.cart, required this.onDelete, required this.onBook});
  final Json cart;
  final VoidCallback onDelete;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final p = obj(pick(cart, ['pooja', 0]));
    if (p.isEmpty) return const SizedBox.shrink();
    final desc = str(p['shortDescription']);
    final type = str(cart['packageType']);
    final pkg = obj(pick(cart, ['packageDetails', type]));
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.lightGrey)),
      child: Stack(clipBehavior: Clip.none, children: [
        const Positioned(
          right: -20,
          bottom: -16,
          child: SiteImage('/icons/Group6334.svg', width: 60, height: 64, placeholderColor: Colors.transparent),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 64,
              height: 64,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: const Color(0xFF4ADE80), borderRadius: BorderRadius.circular(8)),
              child: SiteImage(strOrNull(pick(p, ['media', 0, 'mediaUrl']))),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: Text(str(p['name']), style: AppText.poppins(size: 14, weight: FontWeight.w600, color: AppColors.defaultText, height: 20 / 14)),
                ),
                Text('${desc.length > 90 ? desc.substring(0, 90) : desc} ${desc.length > 90 ? ' ...' : ''}',
                    style: AppText.poppins(size: 12, color: AppColors.defaultText, height: 20 / 12)),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: () => context.push(_poojaPath(str(p['slug']))),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('Know More', style: AppText.poppins(size: 12, weight: FontWeight.w500, color: AppColors.bluntRed)),
                        const SizedBox(width: 8),
                        const SiteImage('/icons/right-arrow.svg', width: 10, height: 10, placeholderColor: Colors.transparent),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Text('Package: ', style: AppText.poppins(size: 12, color: AppColors.defaultText, height: 20 / 12)),
            Text(type.toUpperCase(), style: AppText.poppins(size: 12, weight: FontWeight.w500, color: AppColors.defaultText)),
            GestureDetector(
              onTap: () => context.push(_poojaPath(str(p['slug']))),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('Change', style: AppText.poppins(size: 12, weight: FontWeight.w500, color: AppColors.bluntRed)),
              ),
            ),
          ]),
          if (cart['packageDetails'] != null)
            Text(
              '${truthy(pkg['numberOfPandits']) ? '${str(pkg['numberOfPandits'])} Pandit' : ''}${truthy(pkg['numberOfDays']) ? ' + ${str(pkg['numberOfDays'])} Day' : ''}',
              style: AppText.poppins(size: 16, color: AppColors.defaultText),
            ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('₹ ${formatAmountPutComma(pick(cart, ['amounts', 'fullPayment', 'totalAmount']))}',
                style: AppText.poppins(weight: FontWeight.w600, color: AppColors.defaultText)),
          ),
          const SizedBox(height: 12),
          Material(
            color: AppColors.bluntRed,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onBook,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Book Now', textAlign: TextAlign.center, style: AppText.poppins(size: 16, weight: FontWeight.w500, color: Colors.white)),
              ),
            ),
          ),
        ]),
        Positioned(
          top: -4,
          right: -4,
          child: GestureDetector(
            onTap: onDelete,
            child: const SiteImage('/icons/Cancelbutton.svg', width: 16, height: 16, placeholderColor: Colors.transparent),
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// pages/user/Wishlist.jsx
// ---------------------------------------------------------------------------

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  static const _perPage = 6;
  List<Json> _items = [];
  bool _loading = true;
  // Starts empty: a failed fetch or a reply without totalCount must not
  // invent pages (it used to start at 100, i.e. 17 empty pages).
  int _total = 0;
  int _page = 1;

  /// The last fetch failed (offline / server error): show Retry instead of
  /// "your wishlist is empty".
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    var failed = false;
    try {
      final r = await BmpApi.wishlist(_page, _perPage);
      final d = obj(r.data);
      if (r.statusCode == 200 && intOf(d['statusCode']) == 200) {
        _items = objList(d['body']);
        _total = intOf(d['totalCount'], _items.length);
      } else if (r.statusCode == 200) {
        // BMP_BE answers an empty wishlist with HTTP 200 and
        // {statusCode: 400, message: "No Items in Wishlist"}.
        _items = [];
        _total = 0;
      } else {
        failed = true;
      }
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _failed = failed;
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _fetch();
  }

  void _explore() => context.push(
        '/${Cookies.get('language_name') ?? defaultLanguageName}/${Cookies.get('location_name') ?? defaultLocationName}/pooja',
      );

  Future<void> _remove(String id) async {
    try {
      final r = await BmpApi.removeWishlist(id);
      final d = obj(r.data);
      if (r.statusCode == 200 && intOf(d['statusCode']) == 200) {
        Toast.success(WishlistNotifier.removedMessage);
        setState(() => _items = _items.where((w) => str(w['_id']) != id).toList());
        // Un-highlight this pooja's heart everywhere else in the app.
        if (mounted) ProviderScope.containerOf(context, listen: false).invalidate(wishlistProvider);
      } else {
        Toast.error(str(d['error'], 'Error removing wishlist item'));
      }
    } catch (_) {
      Toast.show('Error removing wishlist item');
    }
  }

  Future<void> _addToCart(Json pooja) async {
    Json? packages;
    try {
      final r = await BmpApi.poojaPackages(str(pooja['packages']));
      final d = obj(r.data);
      if (r.statusCode == 200 && intOf(d['statusCode']) == 200) {
        packages = d;
      } else {
        Toast.show('No Packages available');
      }
    } catch (_) {}
    if (!mounted || packages == null) return;
    final pkg = obj(pick(packages, ['body', 0]));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      barrierColor: AppColors.black40,
      shape: const RoundedRectangleBorder(),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.headerQuote))),
            child: Row(children: [
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Select the package : '),
                    TextSpan(text: cssCapitalize(str(pooja['slug']).replaceAll('-', ' '))),
                  ]),
                  style: AppText.poppins(size: 20, weight: FontWeight.w500, color: AppColors.bluntRed),
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.of(ctx).pop(),
                child: const SiteImage('/icons/Cancelbutton.svg', width: 20, height: 20, placeholderColor: Colors.transparent),
              ),
            ]),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 48),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final t in const [('basic', 'Basic'), ('standard', 'Standard'), ('premium', 'Premium')])
                if (pkg[t.$1] is Map)
                  PoojaPackageCard(
                    packageData: obj(pkg[t.$1]),
                    packageName: t.$2,
                    onKnowMore: () => showKnowMore(ctx, obj(pkg[t.$1]), t.$2, pooja),
                    onBookNow: () {
                      Navigator.of(ctx).pop();
                      _routeToBooking({'poojaId': str(pooja['_id']), 'packageId': str(pkg['_id']), 'packageType': t.$1});
                    },
                  ),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _routeToBooking(Map<String, String> query) async {
    final token = Cookies.get('accessToken');
    final redirect = '?redirecturl=/user/Wishlist';
    if (token == null) {
      context.push('/auth$redirect');
      Toast.show('Please Login To Book Pooja');
      return;
    }
    try {
      final r = await BmpApi.userDetails(token);
      if (!mounted) return;
      if (r.statusCode == 200) {
        context.push(Uri(path: '/booking', queryParameters: query).toString());
      } else {
        context.push('/auth$redirect');
      }
    } catch (_) {
      if (mounted) context.push('/auth$redirect');
    }
  }

  @override
  Widget build(BuildContext context) {
    final nPages = (_total / _perPage).ceil();
    // Phone-width cards: 16px gutters leave room for the large image layout.
    return UserShell(padding: const EdgeInsets.fromLTRB(16, 16, 16, 16), children: [
      if (_loading)
        const AppSpinner()
      else ...[
        if (_items.isNotEmpty)
          Row(children: [
            Expanded(child: Text('My Wishlist (${_items.length})', style: AppText.poppins(weight: FontWeight.w500, color: AppColors.defaultText, height: 1.5))),
          ]),
        PaginationBar(
          nPages: nPages,
          currentPage: _page,
          onPageChange: (p) {
            setState(() {
              _page = p;
              _loading = true;
            });
            _fetch();
          },
        ),
        if (_items.isNotEmpty)
          for (final w in _items) _wishCard(w)
        else
          WishlistEmptyState(
            failed: _failed,
            onExplore: _explore,
            onRetry: _retry,
            onChat: () => openWhatsApp('Namaste BookMyPooja 🙏 I need help choosing a puja.'),
          ),
      ],
    ]);
  }

  Widget _wishCard(Json w) {
    final p = obj(pick(w, ['pooja', 0]));
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.profileBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.lightGrey),
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        _WishCardBody(
          pooja: p,
          onKnowMore: () => context.push('/${Cookies.get('language_name')}/${Cookies.get('location_name')}/pooja/${str(p['slug'])}'),
          onAddToCart: () => _addToCart(p),
        ),
        Positioned(
          top: -6,
          right: -6,
          child: GestureDetector(
            onTap: () => _remove(str(w['_id'])),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: SiteImage('/icons/Cancelbutton.svg', width: 18, height: 18, placeholderColor: Colors.transparent),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A wishlist card: a large image with the title and the start of the
/// description beside it, the description continuing full width below,
/// then rating + "Know More", then price + "ADD TO CART".
class _WishCardBody extends StatelessWidget {
  const _WishCardBody({required this.pooja, required this.onKnowMore, required this.onAddToCart});
  final Json pooja;
  final VoidCallback onKnowMore;
  final VoidCallback onAddToCart;

  static const _image = 96.0;
  static const _gap = 12.0;

  /// Leaves room for the remove (x) button in the top-right corner.
  static const _closeRoom = 18.0;

  /// Measured a hair narrower than drawn so rounding never pushes the text
  /// beside the image onto an extra line.
  static const _measureSlack = 2.0;

  /// Splits [text] into what fits in [lines] lines of [width] and the rest.
  static (String, String) _split(BuildContext context, String text, TextStyle style, double width, int lines) {
    if (text.isEmpty || lines <= 0 || width <= 0) return ('', text);
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: lines,
    )..layout(maxWidth: width - _measureSlack);
    if (!painter.didExceedMaxLines) return (text, '');
    final end = painter.getPositionForOffset(Offset(width, painter.height - 1)).offset;
    // Break at the last space so a word isn't split between the two blocks.
    final cut = text.lastIndexOf(' ', end);
    final at = cut > 0 ? cut : end;
    return (text.substring(0, at).trimRight(), text.substring(at).trimLeft());
  }

  @override
  Widget build(BuildContext context) {
    final title = str(pooja['name']);
    final desc = str(pooja['shortDescription']).replaceAll(RegExp(r'\s+'), ' ').trim();
    // Measured with the style Text actually paints with (it inherits the
    // theme's letter spacing), so the split matches what is drawn.
    final inherited = DefaultTextStyle.of(context).style;
    final titleStyle = inherited.merge(AppText.poppins(size: 15, weight: FontWeight.w600, color: AppColors.defaultText, height: 1.35));
    final descStyle = inherited.merge(AppText.poppins(size: 12, color: AppColors.defaultText.o(.85), height: 20 / 12));

    return LayoutBuilder(builder: (context, c) {
      final sideWidth = c.maxWidth - _image - _gap;
      final scaler = MediaQuery.textScalerOf(context);
      final titlePainter = TextPainter(
        text: TextSpan(text: title, style: titleStyle),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 2,
      )..layout(maxWidth: sideWidth - _closeRoom);
      // As many description lines as fit beside the image under the title.
      final lineHeight = scaler.scale(20);
      final sideLines = ((_image - titlePainter.height - 4) / lineHeight).floor().clamp(0, 3);
      final (head, tail) = _split(context, desc, descStyle, sideWidth, sideLines);

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: _image,
              height: _image,
              child: ColoredBox(
                color: AppColors.black40,
                child: SiteImage(strOrNull(pick(pooja, ['media', 0, 'mediaUrl'])) ?? '/images/aigenerated/Deities.jpeg'),
              ),
            ),
          ),
          const SizedBox(width: _gap),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(right: _closeRoom),
                child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
              ),
              if (head.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(head, maxLines: sideLines, style: descStyle),
              ],
            ]),
          ),
        ]),
        if (tail.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(tail, maxLines: 2, overflow: TextOverflow.ellipsis, style: descStyle),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Row(children: [
              const StarRow(rating: 3),
              const SizedBox(width: 6),
              Flexible(
                child: Text.rich(
                  const TextSpan(children: [
                    TextSpan(text: 'reviews'),
                    TextSpan(text: ' 1.2k', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.defaultText)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.poppins(size: 12, color: AppColors.slate400),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onKnowMore,
            behavior: HitTestBehavior.opaque,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Know More', style: AppText.poppins(size: 12, weight: FontWeight.w500, color: AppColors.bluntRed)),
              const SizedBox(width: 6),
              const SiteImage('/icons/right-arrow.svg', width: 10, height: 10, placeholderColor: Colors.transparent),
            ]),
          ),
        ]),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1, thickness: 1, color: AppColors.lightGrey),
        ),
        Row(children: [
          Expanded(
            child: Text('₹ ${formatAmountPutComma(pooja['price'])}',
                style: AppText.poppins(size: 18, weight: FontWeight.w600, color: AppColors.defaultText)),
          ),
          GestureDetector(
            onTap: onAddToCart,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0x4D8A1C23))),
              child: Text('ADD TO CART', style: AppText.poppins(size: 14, weight: FontWeight.w500, color: AppColors.bluntRed)),
            ),
          ),
        ]),
      ]);
    });
  }
}
