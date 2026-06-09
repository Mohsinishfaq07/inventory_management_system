import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

/// Stores profile pictures under `profile_photos/{uid}/profile.jpg`.
class ProfileStorageService {
  ProfileStorageService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  Future<String> uploadProfilePhoto({
    required String uid,
    required File file,
  }) async {
    final Reference ref =
        _storage.ref().child('profile_photos').child(uid).child('profile.jpg');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }
}
