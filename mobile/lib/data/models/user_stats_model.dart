import 'package:sahayog_mobile/domain/entities/user_stats.dart';

class UserStatsModel extends UserStats {
  const UserStatsModel({
    required super.role,
    super.jobsBidCount,
    super.jobsAcceptedCount,
    super.jobsCompletedCount,
    super.ratingAvg,
    super.ratingCount,
    super.jobsPostedCount,
    super.jobsClosedCount,
    super.activeRequestsCount,
  });

  factory UserStatsModel.fromJson(Map<String, dynamic> json) {
    return UserStatsModel(
      role: json['role'] as String,
      jobsBidCount: json['jobs_bid_count'] as int? ?? 0,
      jobsAcceptedCount: json['jobs_accepted_count'] as int? ?? 0,
      jobsCompletedCount: json['jobs_completed_count'] as int? ?? 0,
      ratingAvg: (json['rating_avg'] as num?)?.toDouble(),
      ratingCount: json['rating_count'] as int? ?? 0,
      jobsPostedCount: json['jobs_posted_count'] as int? ?? 0,
      jobsClosedCount: json['jobs_closed_count'] as int? ?? 0,
      activeRequestsCount: json['active_requests_count'] as int? ?? 0,
    );
  }
}
