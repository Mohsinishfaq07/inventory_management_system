import 'package:flutter/material.dart';
import 'package:flutter_advanced_drawer/flutter_advanced_drawer.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ims/features/auth/data/user_firestore_service.dart';
import 'package:ims/features/auth/domain/user_directory_entry.dart';
import 'package:ims/features/auth/domain/user_designations.dart';
import 'package:ims/features/auth/domain/user_profile.dart';
import 'package:ims/features/auth/presentation/profile_screen.dart';
import 'package:ims/features/inventory/data/asset_firestore_service.dart';
import 'package:ims/features/inventory/domain/asset_locations.dart';
import 'package:ims/features/inventory/domain/models/asset_item.dart';
import 'package:ims/features/inventory/presentation/screens/add_asset_screen.dart';
import 'package:ims/features/inventory/presentation/screens/asset_detail_screen.dart';
import 'package:ims/features/inventory/presentation/screens/assignment_activity_screen.dart';
import 'package:ims/features/inventory/presentation/screens/my_responsibility_screen.dart';
import 'package:ims/features/inventory/presentation/widgets/assignment_line.dart';
import 'package:ims/features/inventory/presentation/widgets/asset_image_preview.dart';
import 'package:ims/features/inventory/presentation/widgets/asset_return_sheet.dart';
import 'package:ims/features/inventory/presentation/widgets/info_chip.dart';

class InventoryHomePage extends StatefulWidget {
  const InventoryHomePage({super.key});

  @override
  State<InventoryHomePage> createState() => _InventoryHomePageState();
}

enum _AssetListFilter {
  all,
  assignedOnly,
  unassignedOnly,
}

const String _assigneeOtherValue = '__other_unregistered__';

class _InventoryHomePageState extends State<InventoryHomePage> {
  final AssetFirestoreService _assetService = AssetFirestoreService();
  final UserFirestoreService _userService = UserFirestoreService();
  final AdvancedDrawerController _drawerController = AdvancedDrawerController();
  final TextEditingController _inventorySearchController =
      TextEditingController();
  _AssetListFilter _listFilter = _AssetListFilter.all;
  /// When set, list shows only assets in this category (matches [categoryKeyForAsset]).
  String? _categoryFilter;
  /// Lowercase, applied only after user taps search (or presses search on keyboard).
  String? _appliedSearchLower;
  String? _appliedSearchDisplay;
  bool _deletingAccount = false;

  @override
  void dispose() {
    _inventorySearchController.dispose();
    super.dispose();
  }

  void _applyInventorySearch() {
    final String t = _inventorySearchController.text.trim();
    setState(() {
      if (t.isEmpty) {
        _appliedSearchLower = null;
        _appliedSearchDisplay = null;
      } else {
        _appliedSearchLower = t.toLowerCase();
        _appliedSearchDisplay = t;
      }
    });
  }

  static bool _assetMatchesSearch(AssetItem a, String qLower) {
    bool hay(String? s) => (s ?? '').toLowerCase().contains(qLower);
    if (hay(a.type)) {
      return true;
    }
    if (hay(a.company)) {
      return true;
    }
    if (hay(a.location)) {
      return true;
    }
    if (hay(a.currentLocation)) {
      return true;
    }
    final AssignmentRecord? asg = a.assignment;
    if (asg != null) {
      if (hay(asg.assignedTo)) {
        return true;
      }
      if (hay(asg.assignedBy)) {
        return true;
      }
      if (hay(asg.location)) {
        return true;
      }
    }
    return false;
  }

  static String _categoryKey(AssetItem a) =>
      a.type.trim().isEmpty ? 'Uncategorized' : a.type;

  /// Assign-to menu: name only (no email), matching product request.
  static String _assigneeDropdownLabel(UserDirectoryEntry u) {
    final String name = u.fullName.trim();
    if (name.isNotEmpty) {
      return name;
    }
    return u.uid;
  }

  Iterable<AssetItem> _visibleAssets(List<AssetItem> assets) {
    Iterable<AssetItem> out;
    switch (_listFilter) {
      case _AssetListFilter.all:
        out = assets;
        break;
      case _AssetListFilter.assignedOnly:
        out = assets.where((AssetItem a) => a.assignment != null);
        break;
      case _AssetListFilter.unassignedOnly:
        out = assets.where((AssetItem a) => a.assignment == null);
        break;
    }
    if (_categoryFilter != null) {
      out = out.where(
        (AssetItem a) => _categoryKey(a) == _categoryFilter,
      );
    }
    if (_appliedSearchLower != null && _appliedSearchLower!.isNotEmpty) {
      final String q = _appliedSearchLower!;
      out = out.where((AssetItem a) => _assetMatchesSearch(a, q));
    }
    return out;
  }

  String _emptyVisibleListMessage() {
    if (_appliedSearchLower != null && _appliedSearchLower!.isNotEmpty) {
      final String q = _appliedSearchDisplay ?? '';
      if (_categoryFilter != null) {
        return 'No assets in “$_categoryFilter” matching “$q”.\n'
            'Try another search or tap search with an empty field to clear.';
      }
      return 'No assets match “$q”.\n'
          'Try another word, or clear the field and tap the search icon.';
    }
    if (_categoryFilter != null) {
      return 'No assets in “$_categoryFilter” with the current filters.\n'
          'Tap the category chip again to clear it.';
    }
    switch (_listFilter) {
      case _AssetListFilter.assignedOnly:
        return 'No assigned items yet.\nTap “All” above to see every asset.';
      case _AssetListFilter.unassignedOnly:
        return 'No free (unassigned) items.\nTap “All” above to see every asset.';
      case _AssetListFilter.all:
        return 'Nothing to show.';
    }
  }

  void _showFirestoreError(Object error) {
    if (!mounted) {
      return;
    }
    String message = 'Could not save to the server.';
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        message =
            'Firestore blocked this (permission denied). In Firebase Console → Firestore → Rules, publish the rules from firestore.rules in this project.';
      } else {
        message = error.message ?? message;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAddAssetScreen() async {
    final AssetItem? createdAsset = await Navigator.of(context).push<AssetItem>(
      MaterialPageRoute<AssetItem>(
        builder: (BuildContext context) => const AddAssetScreen(),
      ),
    );

    if (createdAsset == null || !mounted) {
      return;
    }
    try {
      await _assetService.addAsset(createdAsset);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Asset saved.')),
        );
      }
    } on FirebaseException catch (e) {
      _showFirestoreError(e);
    }
  }

  Future<void> _showAssignSheet(AssetItem asset) async {
    final User? authUser = FirebaseAuth.instance.currentUser;
    if (authUser == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You must be signed in to assign.')),
        );
      }
      return;
    }

    List<UserDirectoryEntry> users;
    try {
      users = await _userService.fetchUsersOrdered();
    } catch (e) {
      if (mounted) {
        _showFirestoreError(e);
      }
      return;
    }
    if (!mounted) {
      return;
    }
    if (users.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No registered users found. Sign up staff first so you can pick assignee.',
          ),
        ),
      );
      return;
    }

    late final UserDirectoryEntry officerEntry;
    try {
      officerEntry =
          users.firstWhere((UserDirectoryEntry u) => u.uid == authUser.uid);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your account is not in the staff directory. Contact an admin.',
            ),
          ),
        );
      }
      return;
    }
    if (officerEntry.designation != userDesignationOfficer) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Only an officer can assign assets.')),
        );
      }
      return;
    }

    final String assignedByDisplayName =
        officerEntry.fullName.trim().isNotEmpty
            ? officerEntry.fullName.trim()
            : (officerEntry.email.trim().isNotEmpty
                ? officerEntry.email.trim()
                : authUser.uid);

    String selectedAssigneeUid = users.first.uid;
    String selectedLocationChoice = assetLocationOptions.first;
    final TextEditingController customLocationController =
        TextEditingController();
    final TextEditingController customAssigneeController =
        TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final bool isOtherAssigneeSelected =
                selectedAssigneeUid == _assigneeOtherValue;
            final UserDirectoryEntry? currentAssignee = isOtherAssigneeSelected
                ? null
                : users.firstWhere(
                    (UserDirectoryEntry u) => u.uid == selectedAssigneeUid,
                    orElse: () => users.first,
                  );
            final bool showLocation = isOtherAssigneeSelected ||
                currentAssignee?.designation != userDesignationOfficer;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Assign ${asset.type}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 14),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Assigned by',
                        border: OutlineInputBorder(),
                      ),
                      child: Text(
                        assignedByDisplayName,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey<String>(selectedAssigneeUid),
                      initialValue: selectedAssigneeUid,
                      decoration: const InputDecoration(
                        labelText: 'Assign to',
                        helperText:
                            'Pick a registered user, or choose Other for external/unregistered.',
                      ),
                      items: <DropdownMenuItem<String>>[
                        ...users
                          .map(
                            (UserDirectoryEntry u) =>
                                DropdownMenuItem<String>(
                              value: u.uid,
                              child: Text(
                                _assigneeDropdownLabel(u),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        const DropdownMenuItem<String>(
                          value: _assigneeOtherValue,
                          child: Text('Other (unregistered user)'),
                        ),
                      ],
                      onChanged: (String? value) {
                        if (value != null) {
                          setModalState(() => selectedAssigneeUid = value);
                        }
                      },
                    ),
                    if (isOtherAssigneeSelected) ...<Widget>[
                      const SizedBox(height: 12),
                      TextField(
                        controller: customAssigneeController,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 256,
                        decoration: const InputDecoration(
                          labelText: 'Other user name',
                          hintText: 'e.g. Vendor technician',
                          border: OutlineInputBorder(),
                          counterText: '',
                        ),
                      ),
                    ],
                    if (showLocation) ...<Widget>[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey<String>(
                          '${selectedAssigneeUid}_$selectedLocationChoice',
                        ),
                        initialValue: selectedLocationChoice,
                        decoration: const InputDecoration(
                          labelText: 'Location',
                          helperText:
                              'Select a site, or Other to type a custom place.',
                        ),
                        items: assetLocationOptionsWithOther
                            .map(
                              (String loc) => DropdownMenuItem<String>(
                                value: loc,
                                child: Text(loc),
                              ),
                            )
                            .toList(),
                        onChanged: (String? value) {
                          if (value != null) {
                            setModalState(() {
                              selectedLocationChoice = value;
                              if (value != assetLocationOther) {
                                customLocationController.clear();
                              }
                            });
                          }
                        },
                      ),
                      if (selectedLocationChoice == assetLocationOther) ...<Widget>[
                        const SizedBox(height: 12),
                        TextField(
                          controller: customLocationController,
                          textCapitalization: TextCapitalization.words,
                          maxLength: 256,
                          decoration: const InputDecoration(
                            labelText: 'Custom location',
                            hintText: 'e.g. Conference room 2',
                            border: OutlineInputBorder(),
                            counterText: '',
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () async {
                              final bool isOtherAssigneeSelected =
                                  selectedAssigneeUid == _assigneeOtherValue;
                              final UserDirectoryEntry? assignee =
                                  isOtherAssigneeSelected
                                      ? null
                                      : users.firstWhere(
                                          (UserDirectoryEntry u) =>
                                              u.uid == selectedAssigneeUid,
                                          orElse: () => users.first,
                                        );
                              final bool needsLocation =
                                  isOtherAssigneeSelected ||
                                      assignee?.designation !=
                                          userDesignationOfficer;
                              String assignedToName = '';
                              String assignedToUid = '';
                              if (isOtherAssigneeSelected) {
                                assignedToName =
                                    customAssigneeController.text.trim();
                                if (assignedToName.isEmpty) {
                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Enter the other user name.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                if (assignedToName.length > 256) {
                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Other user name is too long (max 256 characters).',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                assignedToUid =
                                    'other-${DateTime.now().millisecondsSinceEpoch}';
                              } else {
                                assignedToName = assignee!.fullName;
                                assignedToUid = assignee.uid;
                              }
                              String location = '';
                              if (needsLocation) {
                                if (selectedLocationChoice ==
                                    assetLocationOther) {
                                  location = customLocationController.text
                                      .trim();
                                  if (location.isEmpty) {
                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Enter a custom location or choose a site from the list.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  if (location.length > 256) {
                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Location is too long (max 256 characters).',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                } else {
                                  location = selectedLocationChoice;
                                }
                              }

                              final DateTime now = DateTime.now();
                              try {
                                await _assetService.assignAsset(
                                  assetId: asset.id,
                                  assetType: asset.type,
                                  assetCompany: asset.company,
                                  assignedBy: assignedByDisplayName,
                                  assignedTo: assignedToName,
                                  assignedToUid: assignedToUid,
                                  location: location,
                                  assignedAt: now,
                                );
                                if (context.mounted) {
                                  Navigator.pop(context);
                                }
                              } on FirebaseException catch (e) {
                                if (this.context.mounted) {
                                  _showFirestoreError(e);
                                }
                              }
                            },
                            child: const Text('Assign'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showReturnSheet(AssetItem asset) async {
    await showAssetReturnBottomSheet(context, asset: asset);
  }

  String _formatDateTime(DateTime value) {
    return DateFormat('dd MMM yyyy, hh:mm a').format(value);
  }

  bool _isAssignee(AssetItem asset, String uid) {
    final AssignmentRecord? a = asset.assignment;
    return uid.isNotEmpty && a != null && a.assignedToUid == uid;
  }

  bool _canShowReturn({
    required AssetItem asset,
    required String uid,
    required bool canAssignAssets,
  }) {
    // Officers can always mark an assigned asset as returned/unassigned.
    if (canAssignAssets && asset.assignment != null) {
      return true;
    }
    return _isAssignee(asset, uid);
  }

  Future<String?> _promptPasswordForDeletion() async {
    final TextEditingController controller = TextEditingController();
    bool obscure = true;
    final String? value = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text('Confirm your password'),
              content: TextField(
                controller: controller,
                autofocus: true,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    onPressed: () {
                      setDialogState(() => obscure = !obscure);
                    },
                    icon: Icon(
                      obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(controller.text.trim());
                  },
                  child: const Text('Continue'),
                ),
              ],
            );
          },
        );
      },
    );
    return value;
  }

  Future<void> _deleteMyAccount() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null || _deletingAccount) {
      return;
    }
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete my account?'),
          content: const Text(
            'This permanently removes your login and profile data from this app. '
            'This action cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirm != true || !mounted) {
      return;
    }

    setState(() => _deletingAccount = true);
    try {
      if (user.email != null && user.email!.isNotEmpty) {
        final String? password = await _promptPasswordForDeletion();
        if (password == null || password.isEmpty) {
          return;
        }
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: user.email!,
            password: password,
          ),
        );
      }

      await _userService.deleteMyProfile(user.uid);
      await user.delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your account has been deleted.')),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.code == 'requires-recent-login'
                  ? 'Please sign in again and retry account deletion.'
                  : (e.message ?? 'Could not delete account.'),
            ),
          ),
        );
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showFirestoreError(e);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete account. Try again.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _deletingAccount = false);
      }
    }
  }

  void _openDrawer() {
    _drawerController.showDrawer();
  }

  void _openAssetDetail(
    BuildContext context,
    AssetItem asset, {
    required bool canAssignAssets,
    required String currentUserUid,
  }) {
    final bool canReturn = _canShowReturn(
      asset: asset,
      uid: currentUserUid,
      canAssignAssets: canAssignAssets,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext detailContext) => AssetDetailScreen(
          assetId: asset.id,
          initialAsset: asset,
          canAssignAssets: canAssignAssets,
          onAssign: canAssignAssets && asset.assignment == null
              ? () {
                  Navigator.of(detailContext).pop();
                  _showAssignSheet(asset);
                }
              : null,
          onReturn: canReturn
              ? () {
                  Navigator.of(detailContext).pop();
                  _showReturnSheet(asset);
                }
              : null,
        ),
      ),
    );
  }

  Widget _buildAssetListCard({
    required BuildContext context,
    required AssetItem asset,
    required bool canAssignAssets,
    required String currentUserUid,
    required ThemeData theme,
    required ColorScheme colors,
  }) {
    final AssignmentRecord? assignment = asset.assignment;
    final bool isAssigned = assignment != null;
    final bool canReturn = _canShowReturn(
      asset: asset,
      uid: currentUserUid,
      canAssignAssets: canAssignAssets,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openAssetDetail(
          context,
          asset,
          canAssignAssets: canAssignAssets,
          currentUserUid: currentUserUid,
        ),
        borderRadius: BorderRadius.circular(12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0x14000000),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AssetImagePreview(imagePath: asset.imagePath),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          asset.type,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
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
                              label: isAssigned
                                  ? 'Status: Assigned'
                                  : 'Status: Unassigned',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!isAssigned && canAssignAssets)
                FilledButton.icon(
                  onPressed: () => _showAssignSheet(asset),
                  icon: const Icon(Icons.assignment_ind_outlined),
                  label: const Text('Assign Temporarily'),
                )
              else if (!isAssigned && !canAssignAssets)
                Text(
                  'Only an Officer can assign assets.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                )
              else
                Builder(
                  builder: (BuildContext context) {
                    final AssignmentRecord a = assignment!;
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: const Color(0xFFEAF4EC),
                        border: Border.all(color: const Color(0x33000000)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.verified_user_outlined,
                                size: 18,
                                color: colors.onSecondaryContainer,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Assignment Details',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colors.onSecondaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          AssignmentLine(
                            label: 'Assigned By',
                            value: a.assignedBy,
                          ),
                          AssignmentLine(
                            label: 'Assigned To',
                            value: a.assignedTo,
                          ),
                          if (a.location.isNotEmpty)
                            AssignmentLine(
                              label: 'Location',
                              value: a.location,
                            ),
                          AssignmentLine(
                            label: 'Date & Time',
                            value: _formatDateTime(a.assignedAt),
                          ),
                          AssignmentLine(
                            label: 'Day',
                            value: DateFormat('EEEE').format(a.assignedAt),
                          ),
                          const SizedBox(height: 10),
                          if (canReturn)
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => _showReturnSheet(asset),
                                icon: const Icon(
                                  Icons.assignment_return_outlined,
                                ),
                                label: const Text('Return Asset'),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final String myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return StreamBuilder<String?>(
      stream: _userService.watchUserDesignation(myUid),
      builder: (BuildContext context, AsyncSnapshot<String?> roleSnapshot) {
        final bool canAssignAssets =
            roleSnapshot.data == userDesignationOfficer;
        return StreamBuilder<List<AssetItem>>(
      stream: _assetService.watchAssets(),
      builder: (
        BuildContext context,
        AsyncSnapshot<List<AssetItem>> snapshot,
      ) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('iiap IMS')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  snapshot.error is FirebaseException
                      ? 'Could not load inventory: ${(snapshot.error as FirebaseException).message}'
                      : 'Could not load inventory.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        final List<AssetItem> assets = snapshot.data ?? <AssetItem>[];
        final List<AssetItem> visibleList = _visibleAssets(assets).toList();
        final int totalCount = assets.length;
        final int assignedCount =
            assets.where((AssetItem a) => a.assignment != null).length;
        final int unassignedCount =
            assets.where((AssetItem a) => a.assignment == null).length;

        return AdvancedDrawer(
      controller: _drawerController,
      backdropColor: const Color(0xFF061A0A),
      openRatio: 0.82,
      openScale: 0.88,
      animationCurve: Curves.easeInOutCubic,
      drawer: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: const _SimpleDrawerHeader(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(10, 16, 10, 12),
                children: <Widget>[
                  _DrawerCompactTile(
                    icon: Icons.add_box_outlined,
                    title: 'Add & manage assets',
                    onTap: () async {
                      _drawerController.hideDrawer();
                      await _openAddAssetScreen();
                    },
                  ),
                  _DrawerCompactTile(
                    icon: Icons.task_alt_outlined,
                    title: 'My responsibility',
                    onTap: () {
                      _drawerController.hideDrawer();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              const MyResponsibilityScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerCompactTile(
                    icon: Icons.history_rounded,
                    title: 'Assignment activity',
                    onTap: () {
                      _drawerController.hideDrawer();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              const AssignmentActivityScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _DrawerCompactTile(
                    icon: Icons.logout_rounded,
                    title: 'Sign out',
                    iconTint: const Color(0xFFFFB4AB),
                    onTap: () async {
                      _drawerController.hideDrawer();
                      await FirebaseAuth.instance.signOut();
                    },
                  ),
                  _DrawerCompactTile(
                    icon: Icons.delete_forever_outlined,
                    title: _deletingAccount
                        ? 'Deleting account...'
                        : 'Delete my account',
                    iconTint: const Color(0xFFFFB4AB),
                    onTap: () async {
                      if (_deletingAccount) {
                        return;
                      }
                      _drawerController.hideDrawer();
                      await _deleteMyAccount();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 2,
          leading: IconButton(
            onPressed: _openDrawer,
            icon: ValueListenableBuilder<AdvancedDrawerValue>(
              valueListenable: _drawerController,
              builder: (
                BuildContext context,
                AdvancedDrawerValue value,
                Widget? child,
              ) {
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: Icon(
                    value.visible
                        ? Icons.close_rounded
                        : Icons.menu_rounded,
                    key: ValueKey<bool>(value.visible),
                  ),
                );
              },
            ),
          ),
          title: const Text('Inventory Management'),
          actions: <Widget>[
            if (myUid.isNotEmpty)
              StreamBuilder<UserProfile?>(
                stream: _userService.watchUserProfile(myUid),
                builder: (
                  BuildContext context,
                  AsyncSnapshot<UserProfile?> profileSnap,
                ) {
                  final User? auth = FirebaseAuth.instance.currentUser;
                  final String? url = profileSnap.data?.photoUrl ??
                      auth?.photoURL;
                  final bool hasPhoto =
                      url != null && url.trim().isNotEmpty;
                  return Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: IconButton(
                      tooltip: 'Profile',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (BuildContext context) =>
                                const ProfileScreen(),
                          ),
                        );
                      },
                      icon: CircleAvatar(
                        radius: 18,
                        backgroundColor: colors.primaryContainer,
                        backgroundImage: hasPhoto
                            ? NetworkImage(url.trim())
                            : null,
                        child: hasPhoto
                            ? null
                            : Icon(
                                Icons.person_rounded,
                                size: 22,
                                color: colors.onPrimaryContainer,
                              ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
        body: snapshot.connectionState == ConnectionState.waiting &&
                snapshot.data == null
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(
                slivers: <Widget>[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: _AvailabilityFilterBar(
                        filter: _listFilter,
                        onChanged: (_AssetListFilter f) {
                          setState(() => _listFilter = f);
                        },
                        total: totalCount,
                        assigned: assignedCount,
                        free: unassignedCount,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _AssetCategorySummary(
                      assets: assets,
                      selectedCategoryLabel: _categoryFilter,
                      onCategorySelected: (String label) {
                        setState(() {
                          if (_categoryFilter == label) {
                            _categoryFilter = null;
                          } else {
                            _categoryFilter = label;
                          }
                        });
                      },
                      searchBar: TextField(
                        controller: _inventorySearchController,
                        textInputAction: TextInputAction.search,
                        textCapitalization: TextCapitalization.none,
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: colors.surface,
                          hintText:
                              'Search type, company, location, assignment…',
                          suffixIcon: IconButton(
                            tooltip: 'Search',
                            icon: const Icon(Icons.search_rounded),
                            onPressed: _applyInventorySearch,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: colors.outline.withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                        onSubmitted: (_) => _applyInventorySearch(),
                      ),
                    ),
                  ),
                  if (assets.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No assets added yet.\nOpen the menu (☰) and tap '
                            '"Add & manage assets".',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (visibleList.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _emptyVisibleListMessage(),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 100),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (BuildContext context, int index) {
                            if (index.isOdd) {
                              return const SizedBox(height: 10);
                            }
                            final int i = index ~/ 2;
                            return _buildAssetListCard(
                              context: context,
                              asset: visibleList[i],
                              canAssignAssets: canAssignAssets,
                              currentUserUid: myUid,
                              theme: theme,
                              colors: colors,
                            );
                          },
                          childCount: visibleList.length * 2 - 1,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
      },
    );
      },
    );
  }
}

/// Strip below the app bar: each asset category with total count and
/// assigned vs available quantity (always uses full [assets], not the list filter).
class _AssetCategorySummary extends StatelessWidget {
  const _AssetCategorySummary({
    required this.assets,
    this.selectedCategoryLabel,
    required this.onCategorySelected,
    this.searchBar,
  });

  final List<AssetItem> assets;
  final String? selectedCategoryLabel;
  final ValueChanged<String> onCategorySelected;
  /// Search field above the category chips.
  final Widget? searchBar;

  static String _labelKey(AssetItem a) =>
      a.type.trim().isEmpty ? 'Uncategorized' : a.type;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;

    final Map<String, _CategoryAgg> byLabel = <String, _CategoryAgg>{};
    for (final String t in assetTypes) {
      byLabel[t] = _CategoryAgg();
    }
    for (final AssetItem a in assets) {
      final String key = _labelKey(a);
      byLabel.putIfAbsent(key, () => _CategoryAgg());
      final _CategoryAgg g = byLabel[key]!;
      g.total += 1;
      if (a.assignment != null) {
        g.assigned += 1;
      } else {
        g.unassigned += 1;
      }
    }

    final List<String> ordered = <String>[];
    for (final String t in assetTypes) {
      ordered.add(t);
    }
    final List<String> extras = byLabel.keys
        .where((String k) => !assetTypes.contains(k))
        .toList()
      ..sort();
    ordered.addAll(extras);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border(
          bottom: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ?searchBar,
            if (searchBar != null) const SizedBox(height: 12),
            SizedBox(
              height: 124,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 2),
                itemCount: ordered.length,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(width: 10),
                itemBuilder: (BuildContext context, int index) {
                  final String label = ordered[index];
                  final _CategoryAgg g = byLabel[label]!;
                  return _CategoryStripChip(
                    label: label,
                    assigned: g.assigned,
                    total: g.total,
                    selected: selectedCategoryLabel == label,
                    onTap: () => onCategorySelected(label),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryAgg {
  int total = 0;
  int assigned = 0;
  int unassigned = 0;
}

IconData _categoryIcon(String label) {
  switch (label) {
    case 'Laptop':
      return Icons.laptop_mac_rounded;
    case 'Headphone':
      return Icons.headphones_rounded;
    case 'Camera':
      return Icons.photo_camera_rounded;
    case 'Speaker':
      return Icons.speaker_rounded;
    default:
      return Icons.inventory_2_outlined;
  }
}

/// One category in the horizontal strip: icon → name → assigned/total.
class _CategoryStripChip extends StatelessWidget {
  const _CategoryStripChip({
    required this.label,
    required this.assigned,
    required this.total,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int assigned;
  final int total;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;

    const double chipRadius = 22;

    return Material(
      color: selected
          ? cs.primaryContainer.withValues(alpha: 0.5)
          : cs.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: cs.surfaceTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(chipRadius),
        side: BorderSide(
          color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.55),
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(chipRadius),
        child: SizedBox(
          width: 96,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer.withValues(alpha: 0.75),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    _categoryIcon(label),
                    size: 24,
                    color: cs.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$assigned/$total',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: cs.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SimpleDrawerHeader extends StatelessWidget {
  const _SimpleDrawerHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0B5D1E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: <Widget>[
          Icon(Icons.inventory_2_outlined, color: Colors.white, size: 22),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'iiap IMS',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 16,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// All / Assigned / Free — lives on the home body (removed from drawer).
class _AvailabilityFilterBar extends StatelessWidget {
  const _AvailabilityFilterBar({
    required this.filter,
    required this.onChanged,
    required this.total,
    required this.assigned,
    required this.free,
  });

  final _AssetListFilter filter;
  final ValueChanged<_AssetListFilter> onChanged;
  final int total;
  final int assigned;
  final int free;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: _AvailFilterChip(
            label: 'All',
            count: total,
            selected: filter == _AssetListFilter.all,
            onTap: () => onChanged(_AssetListFilter.all),
            colorScheme: cs,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _AvailFilterChip(
            label: 'Assigned',
            count: assigned,
            selected: filter == _AssetListFilter.assignedOnly,
            onTap: () => onChanged(_AssetListFilter.assignedOnly),
            colorScheme: cs,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _AvailFilterChip(
            label: 'Free',
            count: free,
            selected: filter == _AssetListFilter.unassignedOnly,
            onTap: () => onChanged(_AssetListFilter.unassignedOnly),
            colorScheme: cs,
          ),
        ),
      ],
    );
  }
}

class _AvailFilterChip extends StatelessWidget {
  const _AvailFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    required this.colorScheme,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final TextStyle labelStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: selected
              ? colorScheme.onPrimaryContainer
              : colorScheme.onSurfaceVariant,
        ) ??
        TextStyle(
          fontWeight: FontWeight.w700,
          color: selected
              ? colorScheme.onPrimaryContainer
              : colorScheme.onSurfaceVariant,
        );
    return Material(
      color: selected
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: labelStyle),
              const SizedBox(height: 2),
              Text(
                '$count',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.primary,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerCompactTile extends StatelessWidget {
  const _DrawerCompactTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.iconTint,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Color? iconTint;

  @override
  Widget build(BuildContext context) {
    final Color iconColor = iconTint ?? Colors.white;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: <Widget>[
                Icon(icon, color: iconColor, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
