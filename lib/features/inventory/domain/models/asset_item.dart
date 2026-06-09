class AssetItem {
  AssetItem({
    required this.id,
    required this.type,
    required this.company,
    required this.location,
    this.currentLocation = '',
    required this.createdAtMs,
    required this.imagePath,
    this.assignment,
    this.createdByUid = '',
    this.createdByName = '',
    this.lastEditedByUid = '',
    this.lastEditedByName = '',
    this.lastEditedAtMs = 0,
  });

  final String id;
  final String type;
  final String company;
  final String location;
  /// Free-text where the asset is now (detail screen); [location] is the default site.
  final String currentLocation;
  final int createdAtMs;
  final String? imagePath;
  final AssignmentRecord? assignment;
  final String createdByUid;
  final String createdByName;
  final String lastEditedByUid;
  final String lastEditedByName;
  final int lastEditedAtMs;

  AssetItem copyWith({
    String? id,
    String? type,
    String? company,
    String? location,
    String? currentLocation,
    int? createdAtMs,
    String? imagePath,
    AssignmentRecord? assignment,
    String? createdByUid,
    String? createdByName,
    String? lastEditedByUid,
    String? lastEditedByName,
    int? lastEditedAtMs,
  }) {
    return AssetItem(
      id: id ?? this.id,
      type: type ?? this.type,
      company: company ?? this.company,
      location: location ?? this.location,
      currentLocation: currentLocation ?? this.currentLocation,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      imagePath: imagePath ?? this.imagePath,
      assignment: assignment ?? this.assignment,
      createdByUid: createdByUid ?? this.createdByUid,
      createdByName: createdByName ?? this.createdByName,
      lastEditedByUid: lastEditedByUid ?? this.lastEditedByUid,
      lastEditedByName: lastEditedByName ?? this.lastEditedByName,
      lastEditedAtMs: lastEditedAtMs ?? this.lastEditedAtMs,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'type': type,
      'company': company,
      'location': location,
      if (currentLocation.isNotEmpty) 'currentLocation': currentLocation,
      'createdAtMs': createdAtMs,
      'imagePath': imagePath,
      'assignment': assignment?.toMap(),
      if (createdByUid.isNotEmpty) 'createdByUid': createdByUid,
      if (createdByName.isNotEmpty) 'createdByName': createdByName,
      if (lastEditedByUid.isNotEmpty) 'lastEditedByUid': lastEditedByUid,
      if (lastEditedByName.isNotEmpty) 'lastEditedByName': lastEditedByName,
      if (lastEditedAtMs > 0) 'lastEditedAtMs': lastEditedAtMs,
    };
  }

  factory AssetItem.fromMap(Map<String, dynamic> map) {
    return AssetItem(
      id: map['id'] as String? ?? '',
      type: map['type'] as String? ?? '',
      company: map['company'] as String? ?? '',
      location: map['location'] as String? ?? '',
      currentLocation: map['currentLocation'] as String? ?? '',
      createdAtMs: map['createdAtMs'] as int? ?? 0,
      imagePath: map['imagePath'] as String?,
      assignment: map['assignment'] == null
          ? null
          : AssignmentRecord.fromMap(
              Map<String, dynamic>.from(map['assignment'] as Map),
            ),
      createdByUid: map['createdByUid'] as String? ?? '',
      createdByName: map['createdByName'] as String? ?? '',
      lastEditedByUid: map['lastEditedByUid'] as String? ?? '',
      lastEditedByName: map['lastEditedByName'] as String? ?? '',
      lastEditedAtMs: map['lastEditedAtMs'] as int? ?? 0,
    );
  }
}

class AssignmentRecord {
  AssignmentRecord({
    required this.assignedBy,
    required this.assignedTo,
    required this.assignedToUid,
    required this.location,
    required this.assignedAt,
  });

  final String assignedBy;
  final String assignedTo;
  final String assignedToUid;
  final String location;
  final DateTime assignedAt;

  bool get hasAssigneeUid => assignedToUid.isNotEmpty;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'assignedBy': assignedBy,
      'assignedTo': assignedTo,
      'assignedToUid': assignedToUid,
      'location': location,
      'assignedAtMs': assignedAt.millisecondsSinceEpoch,
    };
  }

  factory AssignmentRecord.fromMap(Map<String, dynamic> map) {
    return AssignmentRecord(
      assignedBy: map['assignedBy'] as String? ?? '',
      assignedTo: map['assignedTo'] as String? ?? '',
      assignedToUid: map['assignedToUid'] as String? ?? '',
      location: map['location'] as String? ?? '',
      assignedAt: DateTime.fromMillisecondsSinceEpoch(
        map['assignedAtMs'] as int? ?? 0,
      ),
    );
  }
}

const List<String> assetTypes = <String>[
  'Laptop',
  'Headphone',
  'Camera',
  'Speaker',
];

/// Dropdown option: show a text field for a custom category when selected.
const String assetTypeOther = 'Other';

/// Preset [assetTypes] plus [assetTypeOther] for form dropdowns.
List<String> get assetTypeDropdownOptions =>
    <String>[...assetTypes, assetTypeOther];

bool isPresetAssetType(String type) => assetTypes.contains(type);
