import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ims/features/auth/domain/user_directory_entry.dart';
import 'package:ims/features/auth/domain/user_profile.dart';

/// Stores app user directory rows in Firestore `users` (one doc per auth uid).
class UserFirestoreService {
  UserFirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _firestore.collection('users');

  /// `users/{uid}.designation` for role checks (e.g. only Officers may assign).
  Stream<String?> watchUserDesignation(String uid) {
    if (uid.isEmpty) {
      return Stream<String?>.value(null);
    }
    return _usersRef.doc(uid).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> doc) =>
              doc.data()?['designation'] as String?,
        );
  }

  Future<UserProfile?> getUserProfile(String uid) async {
    if (uid.isEmpty) {
      return null;
    }
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _usersRef.doc(uid).get();
    if (!doc.exists || doc.data() == null) {
      return null;
    }
    return UserProfile.fromDoc(doc);
  }

  /// Signed-in user's directory row for the profile screen.
  Stream<UserProfile?> watchUserProfile(String uid) {
    if (uid.isEmpty) {
      return Stream<UserProfile?>.value(null);
    }
    return _usersRef.doc(uid).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> doc) {
        if (!doc.exists || doc.data() == null) {
          return null;
        }
        return UserProfile.fromDoc(doc);
      },
        );
  }

  /// Only [fullName], [email], and [photoUrl] may change (Firestore rules).
  Future<void> updateMyProfile({
    required String uid,
    required String fullName,
    required String email,
    String? photoUrl,
    bool clearPhoto = false,
  }) async {
    final Map<String, dynamic> data = <String, dynamic>{
      'fullName': fullName.trim(),
      'email': email.trim(),
    };
    if (clearPhoto) {
      data['photoUrl'] = FieldValue.delete();
    } else if (photoUrl != null && photoUrl.isNotEmpty) {
      data['photoUrl'] = photoUrl;
    }
    await _usersRef.doc(uid).update(data);
  }

  /// Deletes signed-in user's directory row from `users/{uid}`.
  Future<void> deleteMyProfile(String uid) async {
    if (uid.isEmpty) {
      return;
    }
    await _usersRef.doc(uid).delete();
  }

  List<UserDirectoryEntry> _sortedDirectoryEntries(
    Iterable<UserDirectoryEntry> entries,
  ) {
    final List<UserDirectoryEntry> list = entries.toList(growable: true);
    list.sort((UserDirectoryEntry a, UserDirectoryEntry b) {
      final int byName = a.fullName
          .trim()
          .toLowerCase()
          .compareTo(b.fullName.trim().toLowerCase());
      if (byName != 0) {
        return byName;
      }
      final int byEmail =
          a.email.toLowerCase().compareTo(b.email.toLowerCase());
      if (byEmail != 0) {
        return byEmail;
      }
      return a.uid.compareTo(b.uid);
    });
    return List<UserDirectoryEntry>.unmodifiable(list);
  }

  /// One-shot full directory for assign/return pickers.
  ///
  /// With [persistence] enabled, listening with `.first` only sees **cache**
  /// first — often just users this device already loaded — not the full
  /// project directory. This uses the server when possible, then cache if offline.
  Future<List<UserDirectoryEntry>> fetchUsersOrdered() async {
    QuerySnapshot<Map<String, dynamic>> snapshot;
    try {
      snapshot = await _usersRef.get(const GetOptions(source: Source.server));
    } on FirebaseException catch (_) {
      snapshot = await _usersRef.get(const GetOptions(source: Source.cache));
    }
    return _sortedDirectoryEntries(
      snapshot.docs.map(UserDirectoryEntry.fromDoc),
    );
  }

  /// Every `users` document over time, A→Z (updates when any user row changes).
  Stream<List<UserDirectoryEntry>> watchUsersOrdered() {
    return _usersRef.snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> snapshot) =>
              _sortedDirectoryEntries(snapshot.docs.map(UserDirectoryEntry.fromDoc)),
        );
  }

  /// One document per user in `users/{uid}` (internal app: includes sign-up password).
  Future<void> createUserProfile({
    required String uid,
    required String email,
    required String fullName,
    required String designation,
    required String signupPassword,
  }) async {
    await _usersRef.doc(uid).set(<String, dynamic>{
      'uid': uid,
      'email': email,
      'fullName': fullName,
      'designation': designation,
      'password': signupPassword,
      'createdAtMs': DateTime.now().millisecondsSinceEpoch,
    });
  }
}
