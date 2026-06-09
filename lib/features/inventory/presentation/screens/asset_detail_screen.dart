import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ims/features/inventory/data/asset_firestore_service.dart';
import 'package:ims/features/inventory/domain/models/asset_item.dart';
import 'package:ims/features/inventory/presentation/screens/edit_asset_screen.dart';
import 'package:ims/features/inventory/presentation/widgets/assignment_line.dart';
import 'package:ims/features/inventory/presentation/widgets/info_chip.dart';

/// Read-only asset view from the home list; supports edit and optional assign/return.
class AssetDetailScreen extends StatefulWidget {
  const AssetDetailScreen({
    super.key,
    required this.assetId,
    required this.initialAsset,
    required this.canAssignAssets,
    this.onAssign,
    this.onReturn,
  });

  final String assetId;
  final AssetItem initialAsset;
  final bool canAssignAssets;
  final VoidCallback? onAssign;
  final VoidCallback? onReturn;

  @override
  State<AssetDetailScreen> createState() => _AssetDetailScreenState();
}

class _AssetDetailScreenState extends State<AssetDetailScreen> {
  final AssetFirestoreService _service = AssetFirestoreService();

  String _auditLine(String label, String name, int atMs) {
    if (name.isEmpty && atMs <= 0) {
      return '$label —';
    }
    if (atMs > 0) {
      final DateTime dt = DateTime.fromMillisecondsSinceEpoch(atMs);
      final String when = DateFormat('dd MMM yyyy, hh:mm a').format(dt);
      if (name.isEmpty) {
        return '$label $when';
      }
      return '$label $name · $when';
    }
    return '$label $name';
  }

  String _formatDateTime(DateTime value) {
    return DateFormat('dd MMM yyyy, hh:mm a').format(value);
  }

  bool _isHttpUrl(String value) {
    final Uri? u = Uri.tryParse(value);
    return u != null && (u.isScheme('http') || u.isScheme('https'));
  }

  static const BorderRadius _photoTopRadius = BorderRadius.only(
    bottomLeft: Radius.circular(16),
    bottomRight: Radius.circular(16),
  );

  Widget _detailPhoto(AssetItem asset, ThemeData theme) {
    final String? path = asset.imagePath;
    if (path == null || path.isEmpty) {
      return Container(
        height: 200,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: _photoTopRadius,
        ),
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 56,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    if (_isHttpUrl(path)) {
      return ClipRRect(
        borderRadius: _photoTopRadius,
        child: Image.network(
          path,
          height: 220,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (
            BuildContext context,
            Object error,
            StackTrace? stackTrace,
          ) {
            return Container(
              height: 200,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined, size: 48),
            );
          },
        ),
      );
    }
    return ClipRRect(
      borderRadius: _photoTopRadius,
      child: Image.file(
        File(path),
        height: 220,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (
          BuildContext context,
          Object error,
          StackTrace? stackTrace,
        ) {
          return Container(
            height: 200,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image_outlined, size: 48),
          );
        },
      ),
    );
  }

  Future<void> _openEdit(BuildContext context, AssetItem asset) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => EditAssetScreen(asset: asset),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;

    return StreamBuilder<AssetItem?>(
      stream: _service.watchAsset(widget.assetId),
      initialData: widget.initialAsset,
      builder: (BuildContext context, AsyncSnapshot<AssetItem?> snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Asset')),
            body: Center(child: Text('Could not load: ${snap.error}')),
          );
        }
        final AssetItem? asset = snap.data;
        if (asset == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Asset')),
            body: const Center(
              child: Text('This asset is no longer available.'),
            ),
          );
        }

        final AssignmentRecord? assignment = asset.assignment;
        final bool isAssigned = assignment != null;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              asset.type,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _detailPhoto(asset, theme),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    InfoChip(
                      icon: Icons.category_outlined,
                      label: asset.type,
                    ),
                    InfoChip(
                      icon: Icons.business_outlined,
                      label: asset.company,
                    ),
                    if (asset.location.isNotEmpty)
                      InfoChip(
                        icon: Icons.location_on_outlined,
                        label: asset.location,
                      ),
                    InfoChip(
                      icon: isAssigned
                          ? Icons.check_circle_outline
                          : Icons.hourglass_empty_outlined,
                      label: isAssigned ? 'Assigned' : 'Unassigned',
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Activity',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          asset.createdByName.isEmpty
                              ? 'Added by —'
                              : 'Added by ${asset.createdByName}',
                          style: theme.textTheme.bodyMedium,
                        ),
                        if (asset.createdAtMs > 0)
                          Text(
                            'Recorded ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.fromMillisecondsSinceEpoch(asset.createdAtMs))}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        const SizedBox(height: 10),
                        Text(
                          _auditLine(
                            'Last edited by',
                            asset.lastEditedByName,
                            asset.lastEditedAtMs,
                          ),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                if (isAssigned) ...<Widget>[
                  const SizedBox(height: 20),
                  Text(
                    'Assignment',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    color: const Color(0xFFEAF4EC),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: cs.outline.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          AssignmentLine(
                            label: 'Assigned by',
                            value: assignment.assignedBy,
                          ),
                          AssignmentLine(
                            label: 'Assigned to',
                            value: assignment.assignedTo,
                          ),
                          if (assignment.location.isNotEmpty)
                            AssignmentLine(
                              label: 'Location',
                              value: assignment.location,
                            ),
                          AssignmentLine(
                            label: 'Date & time',
                            value: _formatDateTime(assignment.assignedAt),
                          ),
                          AssignmentLine(
                            label: 'Day',
                            value:
                                DateFormat('EEEE').format(assignment.assignedAt),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (widget.onAssign != null || widget.onReturn != null) ...<Widget>[
                  const SizedBox(height: 24),
                  if (widget.onAssign != null)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: widget.onAssign,
                        icon: const Icon(Icons.assignment_ind_outlined),
                        label: const Text('Assign temporarily'),
                      ),
                    ),
                  if (widget.onAssign != null && widget.onReturn != null)
                    const SizedBox(height: 10),
                  if (widget.onReturn != null)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: widget.onReturn,
                        icon: const Icon(Icons.assignment_return_outlined),
                        label: const Text('Return asset'),
                      ),
                    ),
                ],
                if ((widget.onAssign == null && widget.onReturn == null) &&
                    !isAssigned &&
                    !widget.canAssignAssets)
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: Text(
                      'Only an Officer can assign assets.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openEdit(context, asset),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit details'),
                  ),
                ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
