// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

UserModel _$UserModelFromJson(Map<String, dynamic> json) => UserModel(
  action: json['action'] as String? ?? 'register',
  name: json['name'] as String,
  email: json['email'] as String,
  mobile: json['mobile'] as String,
  username: json['username'] as String,
  password: json['password'] as String,
);

Map<String, dynamic> _$UserModelToJson(UserModel instance) => <String, dynamic>{
  'action': instance.action,
  'name': instance.name,
  'email': instance.email,
  'mobile': instance.mobile,
  'username': instance.username,
  'password': instance.password,
};
