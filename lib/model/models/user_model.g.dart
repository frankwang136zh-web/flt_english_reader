// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

UserModel _$UserModelFromJson(Map<String, dynamic> json) => UserModel(
  useId: json['useId'] as String,
  userName: json['userName'] as String,
  email: json['email'] as String,
  varified: json['varified'] as bool,
);

Map<String, dynamic> _$UserModelToJson(UserModel instance) => <String, dynamic>{
  'useId': instance.useId,
  'userName': instance.userName,
  'email': instance.email,
  'varified': instance.varified,
};
