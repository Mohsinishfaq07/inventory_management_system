import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:ims/features/inventory/data/asset_firestore_service.dart';
import 'package:ims/features/inventory/data/asset_storage_service.dart';
import 'package:ims/features/inventory/domain/asset_locations.dart';
import 'package:ims/features/inventory/domain/models/asset_item.dart';

class EditAssetScreen extends StatefulWidget {
  const EditAssetScreen({super.key, required this.asset});

  final AssetItem asset;

  @override
  State<EditAssetScreen> createState() => _EditAssetScreenState();
}

class _EditAssetScreenState extends State<EditAssetScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _customTypeController = TextEditingController();
  final TextEditingController _currentLocationController =
      TextEditingController();
  final AssetFirestoreService _firestore = AssetFirestoreService();
  final AssetStorageService _storage = AssetStorageService();
  late String _selectedType;
  late String _selectedLocation;
  late List<String> _locationChoices;
  XFile? _pickedImage;
  bool _working = false;

  bool _isHttpUrl(String value) {
    final Uri? u = Uri.tryParse(value);
    return u != null && (u.isScheme('http') || u.isScheme('https'));
  }

  @override
  void initState() {
    super.initState();
    _companyController.text = widget.asset.company;
    final String t = widget.asset.type.trim();
    if (t.isEmpty) {
      _selectedType = assetTypes.first;
    } else if (isPresetAssetType(t)) {
      _selectedType = t;
    } else {
      _selectedType = assetTypeOther;
      _customTypeController.text = t;
    }

    _locationChoices = List<String>.of(assetLocationOptions);
    if (!_locationChoices.contains(widget.asset.location) &&
        widget.asset.location.isNotEmpty) {
      _locationChoices = <String>[..._locationChoices, widget.asset.location];
    }
    _selectedLocation = widget.asset.location.isNotEmpty
        ? widget.asset.location
        : _locationChoices.first;
    _currentLocationController.text = widget.asset.currentLocation;
  }

  @override
  void dispose() {
    _companyController.dispose();
    _customTypeController.dispose();
    _currentLocationController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (image != null) {
      setState(() => _pickedImage = image);
    }
  }

  String _auditLine(String label, String name, int atMs) {
    if (name.isEmpty && atMs <= 0) {
      return '$label —';
    }
    if (atMs > 0) {
      final DateTime dt = DateTime.fromMillisecondsSinceEpoch(atMs);
      final String when =
          DateFormat('dd MMM yyyy, hh:mm a').format(dt);
      if (name.isEmpty) {
        return '$label $when';
      }
      return '$label $name · $when';
    }
    return '$label $name';
  }

  Future<void> _save() async {
    if (_companyController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Company is required.')),
      );
      return;
    }
    final String resolvedType = _selectedType == assetTypeOther
        ? _customTypeController.text.trim()
        : _selectedType;
    if (resolvedType.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a category name when “Other” is selected.'),
        ),
      );
      return;
    }

    setState(() => _working = true);
    try {
      String? imagePathToSend;
      if (_pickedImage != null) {
        final String? url = await _storage.uploadAssetImageIfPresent(
          file: File(_pickedImage!.path),
          assetId: widget.asset.id,
        );
        if (url != null && url.isNotEmpty) {
          imagePathToSend = url;
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Photo upload failed; other changes will still be saved.',
              ),
            ),
          );
        }
      }

      await _firestore.updateAssetDetails(
        assetId: widget.asset.id,
        type: resolvedType,
        company: _companyController.text.trim(),
        location: _selectedLocation,
        currentLocation: _currentLocationController.text.trim(),
        imagePath: imagePathToSend,
      );

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Asset updated.')),
      );
      Navigator.of(context).pop();
    } on FirebaseException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.code == 'permission-denied'
                ? 'Firestore blocked this update (check rules).'
                : (e.message ?? 'Update failed.'),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete asset?'),
          content: Text(
            'This will remove “${widget.asset.type}” from inventory. '
            'Assignment will be cleared with the document.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (ok != true || !mounted) {
      return;
    }

    setState(() => _working = true);
    try {
      await _firestore.deleteAsset(
        assetId: widget.asset.id,
        imageUrl: widget.asset.imagePath,
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Asset deleted.')),
      );
      Navigator.of(context).pop();
    } on FirebaseException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Could not delete.'),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  Widget _photoPreview(ThemeData theme) {
    if (_pickedImage != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(_pickedImage!.path),
          height: 160,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      );
    }
    final String? path = widget.asset.imagePath;
    if (path == null || path.isEmpty) {
      return Container(
        height: 120,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.5,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          'No photo',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    if (_isHttpUrl(path)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          path,
          height: 160,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (
            BuildContext context,
            Object error,
            StackTrace? stackTrace,
          ) {
            return Container(
              height: 120,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined),
            );
          },
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.file(
        File(path),
        height: 160,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (
          BuildContext context,
          Object error,
          StackTrace? stackTrace,
        ) {
          return Container(
            height: 120,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image_outlined),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AssetItem a = widget.asset;
    final String added = a.createdByName.isEmpty
        ? '—'
        : a.createdByName;
    final String createdWhen = a.createdAtMs > 0
        ? DateFormat('dd MMM yyyy, hh:mm a').format(
            DateTime.fromMillisecondsSinceEpoch(a.createdAtMs),
          )
        : '—';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit asset'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Delete',
            onPressed: _working ? null : _confirmDelete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Activity',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.35,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Added by $added',
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(
                    'Recorded $createdWhen',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _auditLine('Last edited by', a.lastEditedByName, a.lastEditedAtMs),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _selectedType,
              decoration: const InputDecoration(labelText: 'Asset type'),
              items: assetTypeDropdownOptions
                  .map(
                    (String type) => DropdownMenuItem<String>(
                      value: type,
                      child: Text(type),
                    ),
                  )
                  .toList(),
              onChanged: (String? value) {
                if (value != null) {
                  setState(() {
                    _selectedType = value;
                    if (value != assetTypeOther) {
                      _customTypeController.clear();
                    }
                  });
                }
              },
            ),
            if (_selectedType == assetTypeOther) ...<Widget>[
              const SizedBox(height: 12),
              TextField(
                controller: _customTypeController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Custom category',
                  hintText: 'e.g. Monitor, Projector',
                ),
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedLocation,
              decoration: const InputDecoration(labelText: 'Default location'),
              items: _locationChoices
                  .map(
                    (String loc) => DropdownMenuItem<String>(
                      value: loc,
                      child: Text(loc),
                    ),
                  )
                  .toList(),
              onChanged: (String? value) {
                if (value != null) {
                  setState(() => _selectedLocation = value);
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _currentLocationController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Current location',
                hintText: 'Where it is now (optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _companyController,
              decoration: const InputDecoration(labelText: 'Company name'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.image_outlined),
                label: Text(
                  _pickedImage == null
                      ? 'Replace photo (optional)'
                      : 'Choose different photo',
                ),
              ),
            ),
            const SizedBox(height: 10),
            _photoPreview(theme),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _working ? null : _save,
                icon: _working
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_working ? 'Saving…' : 'Save changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
