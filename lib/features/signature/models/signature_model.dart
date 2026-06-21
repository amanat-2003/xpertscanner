import 'package:flutter/foundation.dart';

@immutable
class SignatureModel {
  final String id;
  final String userId;
  final String fullName;
  final String? initials;
  final String? localCompanyStampPath;
  final String? localSignatureImagePath;

  const SignatureModel({
    required this.id,
    required this.userId,
    required this.fullName,
    this.initials,
    this.localCompanyStampPath,
    this.localSignatureImagePath,
  });

  factory SignatureModel.fromJson(Map<String, dynamic> json) {
    return SignatureModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      fullName: json['full_name'] as String,
      initials: json['initials'] as String?,
      localCompanyStampPath: json['local_company_stamp_path'] as String?,
      localSignatureImagePath: json['local_signature_image_path'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'user_id': userId,
      'full_name': fullName,
      if (initials != null) 'initials': initials,
      if (localCompanyStampPath != null) 'local_company_stamp_path': localCompanyStampPath,
      if (localSignatureImagePath != null) 'local_signature_image_path': localSignatureImagePath,
    };
  }

  SignatureModel copyWith({
    String? id,
    String? userId,
    String? fullName,
    String? initials,
    String? localCompanyStampPath,
    String? localSignatureImagePath,
    bool clearInitials = false,
    bool clearCompanyStamp = false,
    bool clearSignatureImage = false,
  }) {
    return SignatureModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      initials: clearInitials ? null : (initials ?? this.initials),
      localCompanyStampPath: clearCompanyStamp ? null : (localCompanyStampPath ?? this.localCompanyStampPath),
      localSignatureImagePath: clearSignatureImage ? null : (localSignatureImagePath ?? this.localSignatureImagePath),
    );
  }
}
