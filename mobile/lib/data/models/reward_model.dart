import 'package:sahayog_mobile/domain/entities/reward.dart';

class RewardModel extends Reward {
  const RewardModel({
    required super.id,
    required super.name,
    required super.cost,
    required super.isActive,
    super.description,
  });

  factory RewardModel.fromJson(Map<String, dynamic> json) {
    return RewardModel(
      id: json['id'].toString(),
      name: json['name'] as String,
      description: json['description'] as String?,
      cost: json['cost'] as int,
      isActive: json['is_active'] as bool,
    );
  }
}
