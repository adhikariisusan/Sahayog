import 'package:sahayog_mobile/domain/entities/job.dart';

class JobModel extends Job {
  const JobModel({
    required super.id,
    required super.title,
    required super.description,
    required super.categoryId,
    required super.offeredAmount,
    required super.status,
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
      status: json['status'] as String,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      address: json['address'] as String?,
    );
  }
}
