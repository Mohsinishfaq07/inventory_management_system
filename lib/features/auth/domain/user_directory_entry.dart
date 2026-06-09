import 'package:cloud_firestore/cloud_firestore.dart';

/// Row from Firestore `users` (doc id == Firebase Auth uid).
class UserDirectoryEntry {
  const UserDirectoryEntry({
    required this.uid,
    required this.email,
    required this.fullName,
    required this.designation,
  });

  final String uid;
  final String email;
  final String fullName;
  final String designation;

  String get displayLabel {
    if (email.isEmpty) {
      return fullName.isEmpty ? uid : fullName;
    }
    return '$fullName · $email';
  }

  factory UserDirectoryEntry.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    return UserDirectoryEntry(
      uid: doc.id,
      email: data['email'] as String? ?? '',
      fullName: data['fullName'] as String? ?? '',
      designation: data['designation'] as String? ?? '',
    );
  }
}
