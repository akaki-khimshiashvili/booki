// lib/features/venues/data/venue_review_model.dart
class VenueReview {
  final String id;

  /// The reviewer's account id — but only on the signed-in diner's own
  /// review. Everyone else's reviews carry the nil UUID (see
  /// get_venue_reviews), so reviewers stay private, anonymous ones
  /// included. Only ever compared against the current user's id.
  final String userId;
  final int rating;
  final String? comment;
  final DateTime createdAt;
  final bool isAnonymous;
  final String reviewerName;

  VenueReview({
    required this.id,
    required this.userId,
    required this.rating,
    this.comment,
    required this.createdAt,
    required this.isAnonymous,
    required this.reviewerName,
  });

  factory VenueReview.fromJson(Map<String, dynamic> json) {
    return VenueReview(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      rating: (json['rating'] as num).toInt(),
      comment: json['comment'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      isAnonymous: json['is_anonymous'] as bool? ?? false,
      reviewerName: json['reviewer_name'] as String? ?? 'Anonymous',
    );
  }
}
