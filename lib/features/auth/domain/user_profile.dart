import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `users/{uid}` fields used by the profile screen.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.fullName,
    required this.designation,
    this.photoUrl,
  });

  final String uid;
  final String email;
  final String fullName;
  final String designation;
  final String? photoUrl;

  factory UserProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final String? url = data['photoUrl'] as String?;
    return UserProfile(
      uid: doc.id,
      email: data['email'] as String? ?? '',
      fullName: data['fullName'] as String? ?? '',
      designation: data['designation'] as String? ?? '',
      photoUrl: url != null && url.isNotEmpty ? url : null,
    );
  }
}
