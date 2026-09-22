import 'package:sahayog_mobile/data/models/participant_model.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';

class JobModel extends Job {
  const JobModel({
    required super.id,
    required super.title,
    required super.description,
    required super.categoryId,
    required super.offeredAmount,
    required super.status,
    super.agreedAmount,
    super.acceptedProvider,
    super.client,
    super.matchesMyServices,
    super.openOfferCount,
    super.jobDoneConfirmed,
    super.paymentReceivedConfirmed,
    super.ratingStars,
    super.latitude,
    super.longitude,
    super.address,
  });

  factory JobModel.fromJson(Map<String, dynamic> json) {
    return JobModel(
      id: json['id'].toString(),
      title: json['title'] as String,
      description: json['description'] as String,
      categoryId: json['category_id'].toString(),
      offeredAmount: json['offered_amount'] as String,
      agreedAmount: json['agreed_amount'] as String?,
      status: json['status'] as String,
      acceptedProvider: ParticipantModel.maybeFromJson(json['accepted_provider']),
      client: ParticipantModel.maybeFromJson(json['client']),
      matchesMyServices: json['matches_my_services'] as bool? ?? false,
      openOfferCount: json['open_offer_count'] as int? ?? 0,
      jobDoneConfirmed: json['job_done_confirmed'] as bool? ?? false,
      paymentReceivedConfirmed: json['payment_received_confirmed'] as bool? ?? false,
      ratingStars: json['rating_stars'] as int?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      address: json['address'] as String?,
    );
  }
}
