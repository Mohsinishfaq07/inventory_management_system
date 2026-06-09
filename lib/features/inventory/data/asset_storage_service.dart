import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

/// Uploads asset photos to Firebase Storage (`asset_images/{assetId}/...`).
class AssetStorageService {
  AssetStorageService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  /// Returns download URL, or `null` if [file] is missing.
  Future<String?> uploadAssetImageIfPresent({
    required File? file,
    required String assetId,
  }) async {
    if (file == null || !await file.exists()) {
      return null;
    }
    final String objectName =
        '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final Reference ref = _storage
        .ref()
        .child('asset_images')
        .child(assetId)
        .child(objectName);
    await ref.putFile(file);
    return ref.getDownloadURL();
  }
}
