import 'package:sahayog_mobile/domain/entities/job.dart';

class JobModel extends Job {
  const JobModel({
    required super.id,
    required super.title,
    required super.description,
    required super.category,
    required super.askingPrice,
    required super.status,
  });

  factory JobModel.fromJson(Map<String, dynamic> json) {
    return JobModel(
      id: json['id'].toString(),
      title: json['title'] as String,
      description: json['description'] as String,
      category: json['category'] as String,
      askingPrice: json['asking_price'] as String,
      status: json['status'] as String,
    );
  }
}
