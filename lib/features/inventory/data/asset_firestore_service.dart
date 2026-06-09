import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:ims/features/inventory/domain/models/asset_item.dart';
import 'package:ims/features/inventory/domain/models/assignment_activity.dart';

class AssetFirestoreService {
  AssetFirestoreService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;

  CollectionReference<Map<String, dynamic>> get _assetsRef =>
      _firestore.collection('assets');

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _assignmentActivitiesRef =>
      _firestore.collection('assignment_activities');

  /// Newest first; shared feed for all staff.
  Stream<List<AssignmentActivity>> watchAssignmentActivities({int limit = 200}) {
    return _assignmentActivitiesRef
        .orderBy('assignedAtMs', descending: true)
        .limit(limit)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
      return snapshot.docs
          .map(
            (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                AssignmentActivity.fromDoc(doc),
          )
          .toList(growable: false);
    });
  }

  Future<String> _displayNameForUid(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> snap =
        await _usersRef.doc(uid).get();
    final String? fullName = snap.data()?['fullName'] as String?;
    if (fullName != null && fullName.trim().isNotEmpty) {
      return fullName.trim();
    }
    final User? u = _auth.currentUser;
    if (u != null && u.uid == uid) {
      return u.email ?? uid;
    }
    return uid;
  }

  Map<String, dynamic> _auditStampNow(String uid, String name) {
    final int now = DateTime.now().millisecondsSinceEpoch;
    return <String, dynamic>{
      'lastEditedByUid': uid,
      'lastEditedByName': name,
      'lastEditedAtMs': now,
    };
  }

  Stream<List<AssetItem>> watchAssets() {
    return _assetsRef
        .orderBy('createdAtMs', descending: true)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
      return snapshot.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
        return AssetItem.fromMap(doc.data());
      }).toList();
    });
  }

  /// Live updates for a single asset (detail screen).
  Stream<AssetItem?> watchAsset(String assetId) {
    if (assetId.isEmpty) {
      return Stream<AssetItem?>.value(null);
    }
    return _assetsRef.doc(assetId).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> doc) {
        if (!doc.exists || doc.data() == null) {
          return null;
        }
        return AssetItem.fromMap(doc.data()!);
      },
        );
  }

  Future<void> addAsset(AssetItem asset) async {
    final User? u = _auth.currentUser;
    final Map<String, dynamic> map = asset.toMap();
    if (u != null) {
      final String name = await _displayNameForUid(u.uid);
      map['createdByUid'] = u.uid;
      map['createdByName'] = name;
      map.addAll(_auditStampNow(u.uid, name));
    }
    await _assetsRef.doc(asset.id).set(map);
  }

  Future<void> updateAssetDetails({
    required String assetId,
    required String type,
    required String company,
    required String location,
    required String currentLocation,
    String? imagePath,
  }) async {
    final User? u = _auth.currentUser;
    if (u == null) {
      throw StateError('Not signed in');
    }
    final String name = await _displayNameForUid(u.uid);
    final Map<String, dynamic> update = <String, dynamic>{
      'type': type,
      'company': company,
      'location': location,
      'currentLocation': currentLocation,
      ..._auditStampNow(u.uid, name),
    };
    if (imagePath != null) {
      update['imagePath'] = imagePath;
    }
    await _assetsRef.doc(assetId).update(update);
  }

  Future<void> deleteAsset({
    required String assetId,
    String? imageUrl,
  }) async {
    await _assetsRef.doc(assetId).delete();
    if (imageUrl != null && _isHttpUrl(imageUrl)) {
      try {
        await _storage.refFromURL(imageUrl).delete();
      } catch (_) {
        // Best-effort; file may already be gone or not in Storage.
      }
    }
  }

  bool _isHttpUrl(String value) {
    final Uri? u = Uri.tryParse(value);
    return u != null && (u.isScheme('http') || u.isScheme('https'));
  }

  Future<void> assignAsset({
    required String assetId,
    required String assetType,
    required String assetCompany,
    required String assignedBy,
    required String assignedTo,
    required String assignedToUid,
    required String location,
    required DateTime assignedAt,
  }) async {
    final User? u = _auth.currentUser;
    if (u == null) {
      throw StateError('Not signed in');
    }
    final String name = await _displayNameForUid(u.uid);

    final Map<String, dynamic> updateData = <String, dynamic>{
      'assignment': AssignmentRecord(
        assignedBy: assignedBy,
        assignedTo: assignedTo,
        assignedToUid: assignedToUid,
        location: location,
        assignedAt: assignedAt,
      ).toMap(),
    };

    if (location.isNotEmpty) {
      updateData['location'] = location;
    }

    if (name.isNotEmpty) {
      updateData.addAll(_auditStampNow(u.uid, name));
    }

    final WriteBatch batch = _firestore.batch();
    batch.update(_assetsRef.doc(assetId), updateData);
    final DocumentReference<Map<String, dynamic>> activityDoc =
        _assignmentActivitiesRef.doc();
    batch.set(activityDoc, <String, dynamic>{
      'assetId': assetId,
      'assetType': assetType,
      'assetCompany': assetCompany,
      'assignedByUid': u.uid,
      'assignedByName': assignedBy,
      'assignedToUid': assignedToUid,
      'assignedToName': assignedTo,
      'location': location,
      'assignedAtMs': assignedAt.millisecondsSinceEpoch,
    });
    await batch.commit();
  }

  /// Assets currently assigned to this Firebase Auth user (for "My responsibility").
  Stream<List<AssetItem>> watchAssetsAssignedTo(String assigneeUid) {
    if (assigneeUid.isEmpty) {
      return Stream<List<AssetItem>>.value(<AssetItem>[]);
    }
    return _assetsRef
        .where('assignment.assignedToUid', isEqualTo: assigneeUid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
      return snapshot.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
        return AssetItem.fromMap(doc.data());
      }).toList(growable: false);
    });
  }

  Future<void> unassignAsset({required String assetId}) async {
    final User? u = _auth.currentUser;
    final Map<String, dynamic> updateData = <String, dynamic>{
      'assignment': null,
    };
    if (u != null) {
      final String name = await _displayNameForUid(u.uid);
      updateData.addAll(_auditStampNow(u.uid, name));
    }
    await _assetsRef.doc(assetId).update(updateData);
  }
}
