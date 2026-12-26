import 'package:flutter/foundation.dart';

import '../../core/api/bmp_api.dart';
import '../../core/utils/json.dart';

/// Tag codes are fixed in BMP_BE (`order-review.constants.ts`); the labels
/// live here so they can be translated later without a backend change.
const positiveRatingTags = ['ON_TIME', 'EXPLAINED_RITUALS', 'WELL_PREPARED', 'POLITE', 'GOOD_SAMAGRI'];
const negativeRatingTags = ['CAME_LATE', 'FELT_RUSHED', 'SAMAGRI_MISSING', 'DID_NOT_EXPLAIN', 'ASKED_EXTRA_MONEY', 'BEHAVIOUR'];

const ratingTagLabels = {
  'ON_TIME': 'On time',
  'EXPLAINED_RITUALS': 'Explained the rituals',
  'WELL_PREPARED': 'Well prepared',
  'POLITE': 'Polite',
  'GOOD_SAMAGRI': 'Good samagri',
  'CAME_LATE': 'Came late',
  'FELT_RUSHED': 'Felt rushed',
  'SAMAGRI_MISSING': 'Samagri missing',
  'DID_NOT_EXPLAIN': 'Did not explain',
  'ASKED_EXTRA_MONEY': 'Asked for extra money',
  'BEHAVIOUR': 'Behaviour',
};

/// 4–5 stars → positive tags, 1–3 → negative tags.
List<String> tagsForRating(int stars) => stars >= 4 ? positiveRatingTags : negativeRatingTags;

const starLabels = {1: 'Very poor', 2: 'Poor', 3: 'Okay', 4: 'Good', 5: 'Excellent'};

const googleReviewUrl = 'https://g.page/r/CTDQ80l1GoI5EAI/review';

/// Ratings at or below this get the "Our team will contact you" message.
const lowRatingThreshold = 2;

/// Where the rating sheet was opened from (analytics + "Not now" counting).
enum RatingSource {
  push('push'),
  appOpen('app_open'),
  orders('orders');

  const RatingSource(this.code);
  final String code;

  /// Automatic prompts count "Not now" / closing towards the 24h / 3x rule.
  bool get isPrompt => this != RatingSource.orders;
}

/// `context` from `GET /pooja-reviews/order/:id` or `/pooja-reviews/pending`.
class RatingContext {
  const RatingContext({
    required this.orderId,
    required this.poojaName,
    this.poojaImage,
    this.bookingDate = '',
    this.bookingTimeSlot = '',
    this.panditName,
    this.panditAvailable = false,
  });

  factory RatingContext.fromJson(Json j) => RatingContext(
    orderId: str(j['orderId']),
    poojaName: str(j['poojaName']),
    poojaImage: strOrNull(j['poojaImage']),
    bookingDate: str(j['bookingDate']),
    bookingTimeSlot: str(j['bookingTimeSlot']),
    panditName: strOrNull(j['panditName']),
    panditAvailable: j['panditAvailable'] == true,
  );

  final String orderId;
  final String poojaName;
  final String? poojaImage;
  final String bookingDate;
  final String bookingTimeSlot;
  final String? panditName;

  /// false → no pandit rating; the pooja rating becomes required.
  final bool panditAvailable;
}

/// A submitted review (`review` on an order).
class OrderRating {
  const OrderRating({this.panditRating, this.poojaRating, this.tags = const [], this.comment = '', this.createdAt});

  static OrderRating? fromJson(Object? v) {
    if (v is! Map) return null;
    final j = obj(v);
    return OrderRating(
      panditRating: j['panditRating'] == null ? null : intOf(j['panditRating']),
      poojaRating: j['poojaRating'] == null ? null : intOf(j['poojaRating']),
      tags: list(j['tags']).map((t) => '$t').toList(),
      comment: str(j['comment']),
      createdAt: DateTime.tryParse(str(j['createdAt']))?.toLocal(),
    );
  }

  final int? panditRating;
  final int? poojaRating;
  final List<String> tags;
  final String comment;
  final DateTime? createdAt;

  /// The rating shown on the order card (pandit if given, else pooja).
  int get primary => panditRating ?? poojaRating ?? 0;

  bool get isLow => [panditRating, poojaRating].any((r) => r != null && r <= lowRatingThreshold);
}

/// rating_prompt_shown / rating_dismissed / rating_submitted /
/// google_review_tapped → `POST /pooja-reviews/events`. Never the comment
/// text or customer details. Fire-and-forget.
class RatingAnalytics {
  RatingAnalytics._();

  static void log(String event, {String? orderId, RatingSource? source, int? stars, int? tagCount}) {
    final data = <String, dynamic>{'event': event, 'orderId': ?orderId, 'source': ?source?.code, 'stars': ?stars, 'tagCount': ?tagCount};
    () async {
      try {
        await BmpApi.logOrderReviewEvent(data);
      } catch (e) {
        debugPrint('[rating] analytics $event failed: $e');
      }
    }();
  }
}
