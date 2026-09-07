import 'package:sahayog_mobile/data/models/bid_model.dart';
import 'package:sahayog_mobile/data/models/job_model.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';

class JobEngagementModel extends JobEngagement {
  const JobEngagementModel({required super.job, required super.myOffer, required super.stage});

  factory JobEngagementModel.fromJson(Map<String, dynamic> json) {
    return JobEngagementModel(
      job: JobModel.fromJson(json['job'] as Map<String, dynamic>),
      myOffer: BidModel.fromJson(json['my_offer'] as Map<String, dynamic>),
      stage: EngagementStage.fromApi(json['stage'] as String),
    );
  }
}
