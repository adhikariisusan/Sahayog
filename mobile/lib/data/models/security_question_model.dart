import 'package:sahayog_mobile/domain/entities/security_question.dart';

class SecurityQuestionModel extends SecurityQuestion {
  const SecurityQuestionModel({required super.id, required super.text});

  factory SecurityQuestionModel.fromJson(Map<String, dynamic> json) {
    return SecurityQuestionModel(id: json['id'].toString(), text: json['text'] as String);
  }
}
