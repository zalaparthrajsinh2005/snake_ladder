import 'package:json_annotation/json_annotation.dart';

part 'user_model.g.dart';

@JsonSerializable()
class UserModel {
  @JsonKey(defaultValue: 'register')
  final String action;
  final String name;
  final String email;
  final String mobile;
  final String username;
  final String password;

  UserModel({
    this.action = 'register',
    required this.name,
    required this.email,
    required this.mobile,
    required this.username,
    required this.password,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) =>
      _$UserModelFromJson(json);

  Map<String, dynamic> toJson() => _$UserModelToJson(this);
}
