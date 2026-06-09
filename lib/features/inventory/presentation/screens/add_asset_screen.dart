import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ims/features/inventory/data/asset_firestore_service.dart';
import 'package:ims/features/inventory/data/asset_storage_service.dart';
import 'package:ims/features/inventory/domain/asset_locations.dart';
import 'package:ims/features/inventory/domain/models/asset_item.dart';
import 'package:ims/features/inventory/presentation/screens/edit_asset_screen.dart';
import 'package:ims/features/inventory/presentation/widgets/asset_image_preview.dart';
import 'package:ims/features/inventory/presentation/widgets/info_chip.dart';

/// Add new assets and open the full list for edit/delete (tabs).
class AddAssetScreen extends StatefulWidget {
  const AddAssetScreen({super.key});

  @override
  State<AddAssetScreen> createState() => _AddAssetScreenState();
}

class _AddAssetScreenState extends State<AddAssetScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Assets'),
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(text: 'Add new'),
              Tab(text: 'Manage'),
            ],
          ),
        ),
        body: const TabBarView(
          children: <Widget>[
            _AddAssetTab(),
            _ManageAssetsTab(),
          ],
        ),
      ),
    );
  }
}

class _AddAssetTab extends StatefulWidget {
  const _AddAssetTab();

  @override
  State<_AddAssetTab> createState() => _AddAssetTabState();
}

class _AddAssetTabState extends State<_AddAssetTab> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _customTypeController = TextEditingController();
  String _selectedDropdownType = assetTypes.first;
  String _selectedLocation = assetLocationOptions.first;
  XFile? _selectedImage;
  bool _saving = false;
  final AssetStorageService _storage = AssetStorageService();

  @override
  void dispose() {
    _companyController.dispose();
    _customTypeController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (image != null) {
      setState(() {
        _selectedImage = image;
      });
    }
  }

  Future<void> _save() async {
    if (_companyController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Company is required.')),
      );
      return;
    }
    final String resolvedType = _selectedDropdownType == assetTypeOther
        ? _customTypeController.text.trim()
        : _selectedDropdownType;
    if (resolvedType.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a category name when “Other” is selected.'),
        ),
      );
      return;
    }

    final String assetId = DateTime.now().microsecondsSinceEpoch.toString();
    setState(() => _saving = true);
    try {
      String? imageRef = _selectedImage?.path;
      if (_selectedImage != null) {
        final String? url = await _storage.uploadAssetImageIfPresent(
          file: File(_selectedImage!.path),
          assetId: assetId,
        );
        if (url != null && url.isNotEmpty) {
          imageRef = url;
        }
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(
        AssetItem(
          id: assetId,
          type: resolvedType,
          company: _companyController.text.trim(),
          location: _selectedLocation,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
          imagePath: imageRef,
        ),
      );
    } on FirebaseException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.code == 'permission-denied'
                ? 'Storage blocked upload (check Storage rules).'
                : (e.message ?? 'Image upload failed.'),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save asset: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DropdownButtonFormField<String>(
            initialValue: _selectedDropdownType,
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
                  _selectedDropdownType = value;
                  if (value != assetTypeOther) {
                    _customTypeController.clear();
                  }
                });
              }
            },
          ),
          if (_selectedDropdownType == assetTypeOther) ...<Widget>[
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
            decoration: const InputDecoration(labelText: 'Default Location'),
            items: assetLocationOptions
                .map(
                  (String loc) => DropdownMenuItem<String>(
                    value: loc,
                    child: Text(loc),
                  ),
                )
                .toList(),
            onChanged: (String? value) {
              if (value != null) {
                setState(() {
                  _selectedLocation = value;
                });
              }
            },
          ),
          TextField(
            controller: _companyController,
            decoration: const InputDecoration(labelText: 'Company Name'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.image_outlined),
              label: Text(
                _selectedImage == null
                    ? 'Upload Asset Image (Optional)'
                    : 'Change Selected Image',
              ),
            ),
          ),
          if (_selectedImage != null) ...<Widget>[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                File(_selectedImage!.path),
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving…' : 'Save Asset'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ManageAssetsTab extends StatelessWidget {
  const _ManageAssetsTab();

  @override
  Widget build(BuildContext context) {
    final AssetFirestoreService service = AssetFirestoreService();
    final ThemeData theme = Theme.of(context);

    return StreamBuilder<List<AssetItem>>(
      stream: service.watchAssets(),
      builder: (
        BuildContext context,
        AsyncSnapshot<List<AssetItem>> snapshot,
      ) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                snapshot.error is FirebaseException
                    ? 'Could not load: ${(snapshot.error as FirebaseException).message}'
                    : 'Could not load assets.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final List<AssetItem> assets = snapshot.data ?? <AssetItem>[];
        if (assets.isEmpty) {
          return Center(
            child: Text(
              'No assets yet.\nUse the “Add new” tab.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          itemCount: assets.length,
          separatorBuilder:
              (BuildContext context, int index) => const SizedBox(height: 8),
          itemBuilder: (BuildContext context, int index) {
            final AssetItem a = assets[index];
            final bool assigned = a.assignment != null;
            return Card(
              child: ListTile(
                leading: AssetImagePreview(imagePath: a.imagePath),
                title: Text(
                  a.type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${a.company} · ${a.location.isEmpty ? '—' : a.location}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        InfoChip(
                          icon: assigned
                              ? Icons.assignment_turned_in_outlined
                              : Icons.inventory_2_outlined,
                          label: assigned ? 'Assigned' : 'Unassigned',
                        ),
                      ],
                    ),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) =>
                          EditAssetScreen(asset: a),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}
