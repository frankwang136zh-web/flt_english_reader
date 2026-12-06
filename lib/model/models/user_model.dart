import 'package:json_annotation/json_annotation.dart';
part 'user_model.g.dart';
@JsonSerializable()
class UserModel {
  final String useId;
  final String userName;
  final String email;
  final bool varified;

  UserModel({
    required this.useId,
    required this.userName,
    required this.email,
    required this.varified,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return _$UserModelFromJson(json);
  }

  Map<String, dynamic> toJson() {
    return _$UserModelToJson(this);
  }
}