import 'package:cloud_firestore/cloud_firestore.dart';

enum SubscriptionStatus { free, premium }

SubscriptionStatus subscriptionStatusFromString(String? value) {
  return value == 'premium' ? SubscriptionStatus.premium : SubscriptionStatus.free;
}

/// Mirrors users/{uid} (§3). subscriptionStatus/subscriptionExpiresAt are
/// never written by the client — only Cloud Functions set them.
class UserModel {
  final String uid;
  final String email;
  final String displayName;
  final bool isGuest;
  final SubscriptionStatus subscriptionStatus;
  final DateTime? subscriptionExpiresAt;
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.isGuest,
    required this.subscriptionStatus,
    required this.subscriptionExpiresAt,
    required this.createdAt,
  });

  bool get isPremium =>
      subscriptionStatus == SubscriptionStatus.premium &&
      subscriptionExpiresAt != null &&
      subscriptionExpiresAt!.isAfter(DateTime.now());

  factory UserModel.fromFirestore(String uid, Map<String, dynamic> data) {
    return UserModel(
      uid: uid,
      email: data['email'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      isGuest: data['isGuest'] as bool? ?? false,
      subscriptionStatus: subscriptionStatusFromString(data['subscriptionStatus'] as String?),
      subscriptionExpiresAt: (data['subscriptionExpiresAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toNewUserDoc() => {
    'email': email,
    'displayName': displayName,
    'isGuest': isGuest,
    'subscriptionStatus': 'free',
    'createdAt': FieldValue.serverTimestamp(),
  };
}
