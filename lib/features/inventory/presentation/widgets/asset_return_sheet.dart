import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ims/features/auth/data/user_firestore_service.dart';
import 'package:ims/features/auth/domain/user_directory_entry.dart';
import 'package:ims/features/auth/domain/user_designations.dart';
import 'package:ims/features/inventory/data/asset_firestore_service.dart';
import 'package:ims/features/inventory/domain/models/asset_item.dart';

String _assigneeMenuLabel(UserDirectoryEntry u) {
  final String name = u.fullName.trim();
  if (name.isNotEmpty) {
    return name;
  }
  return u.uid;
}

void _showFirestoreError(BuildContext context, Object error) {
  String message = 'Could not save to the server.';
  if (error is FirebaseException) {
    if (error.code == 'permission-denied') {
      message =
          'Firestore blocked this (permission denied). Check that your security rules are published.';
    } else {
      message = error.message ?? message;
    }
  }
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

String _formatDateTime(DateTime value) {
  return DateFormat('dd MMM yyyy, hh:mm a').format(value);
}

/// Return flow: current user as returner, officer picker as receiver; then [unassignAsset].
Future<void> showAssetReturnBottomSheet(
  BuildContext context, {
  required AssetItem asset,
}) async {
  final User? authUser = FirebaseAuth.instance.currentUser;
  if (authUser == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('You must be signed in to return an asset.')),
    );
    return;
  }

  final UserFirestoreService userService = UserFirestoreService();
  final AssetFirestoreService assetService = AssetFirestoreService();

  List<UserDirectoryEntry> users;
  try {
    users = await userService.fetchUsersOrdered();
  } catch (e) {
    if (context.mounted) {
      _showFirestoreError(context, e);
    }
    return;
  }
  if (!context.mounted) {
    return;
  }

  late final UserDirectoryEntry returningUser;
  try {
    returningUser =
        users.firstWhere((UserDirectoryEntry u) => u.uid == authUser.uid);
  } catch (_) {
    if (context.mounted) {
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

  final List<UserDirectoryEntry> officers = users
      .where(
        (UserDirectoryEntry u) => u.designation == userDesignationOfficer,
      )
      .toList();
  if (officers.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No officers found in the directory. Add at least one Officer.',
          ),
        ),
      );
    }
    return;
  }

  String selectedReceiverUid = officers.first.uid;
  final String returnedByLabel = _assigneeMenuLabel(returningUser);

  final ScaffoldMessengerState scaffoldMessenger =
      ScaffoldMessenger.of(context);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (BuildContext sheetContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setModalState) {
          final UserDirectoryEntry receivingOfficer = officers.firstWhere(
            (UserDirectoryEntry u) => u.uid == selectedReceiverUid,
            orElse: () => officers.first,
          );
          final String receivedByLabel = _assigneeMenuLabel(receivingOfficer);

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
                    'Return ${asset.type}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 14),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Returned by (you)',
                      border: OutlineInputBorder(),
                      helperText: 'The signed-in user returning the asset.',
                    ),
                    child: Text(
                      returnedByLabel,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>(selectedReceiverUid),
                    initialValue: selectedReceiverUid,
                    decoration: const InputDecoration(
                      labelText: 'Received by (officer)',
                      helperText:
                          'Officer who acknowledges receipt of the asset.',
                    ),
                    items: officers
                        .map(
                          (UserDirectoryEntry u) => DropdownMenuItem<String>(
                            value: u.uid,
                            child: Text(
                              _assigneeMenuLabel(u),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (String? value) {
                      if (value != null) {
                        setModalState(() => selectedReceiverUid = value);
                      }
                    },
                  ),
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
                            final DateTime now = DateTime.now();
                            try {
                              await assetService.unassignAsset(
                                assetId: asset.id,
                              );
                              if (!context.mounted) {
                                return;
                              }
                              Navigator.pop(context);
                              scaffoldMessenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Returned by $returnedByLabel, received by '
                                    '$receivedByLabel · ${_formatDateTime(now)} '
                                    '(${DateFormat('EEEE').format(now)}).',
                                  ),
                                ),
                              );
                            } on FirebaseException catch (e) {
                              _showFirestoreError(sheetContext, e);
                            }
                          },
                          child: const Text('Return'),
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
