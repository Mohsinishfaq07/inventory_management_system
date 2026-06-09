import 'package:cloud_firestore/cloud_firestore.dart';

/// One log row when an Officer assigns an asset (visible to all signed-in users).
class AssignmentActivity {
  const AssignmentActivity({
    required this.id,
    required this.assetId,
    required this.assetType,
    required this.assetCompany,
    required this.assignedByUid,
    required this.assignedByName,
    required this.assignedToUid,
    required this.assignedToName,
    required this.location,
    required this.assignedAtMs,
  });

  final String id;
  final String assetId;
  final String assetType;
  final String assetCompany;
  final String assignedByUid;
  final String assignedByName;
  final String assignedToUid;
  final String assignedToName;
  final String location;
  final int assignedAtMs;

  factory AssignmentActivity.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    return AssignmentActivity(
      id: doc.id,
      assetId: data['assetId'] as String? ?? '',
      assetType: data['assetType'] as String? ?? '',
      assetCompany: data['assetCompany'] as String? ?? '',
      assignedByUid: data['assignedByUid'] as String? ?? '',
      assignedByName: data['assignedByName'] as String? ?? '',
      assignedToUid: data['assignedToUid'] as String? ?? '',
      assignedToName: data['assignedToName'] as String? ?? '',
      location: data['location'] as String? ?? '',
      assignedAtMs: data['assignedAtMs'] as int? ?? 0,
    );
  }
}
