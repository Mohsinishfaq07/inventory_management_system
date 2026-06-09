import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ims/features/inventory/data/asset_firestore_service.dart';
import 'package:ims/features/inventory/domain/models/asset_item.dart';
import 'package:ims/features/inventory/presentation/widgets/asset_return_sheet.dart';
import 'package:ims/features/inventory/presentation/widgets/assignment_line.dart';
import 'package:ims/features/inventory/presentation/widgets/asset_image_preview.dart';
import 'package:ims/features/inventory/presentation/widgets/info_chip.dart';

/// Lists assets assigned to the signed-in user (`assignment.assignedToUid`).
class MyResponsibilityScreen extends StatelessWidget {
  const MyResponsibilityScreen({super.key});

  String _formatDateTime(DateTime value) {
    return DateFormat('dd MMM yyyy, hh:mm a').format(value);
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final AssetFirestoreService service = AssetFirestoreService();

    if (user == null || user.uid.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('My responsibility')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Sign in to see your assigned assets.'),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('My responsibility'),
      ),
      body: StreamBuilder<List<AssetItem>>(
        stream: service.watchAssetsAssignedTo(user.uid),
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
                      : 'Could not load your assignments.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<AssetItem> mine = snapshot.data ?? <AssetItem>[];
          final int n = mine.length;

          if (mine.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'You have no assets assigned to you yet.\n'
                  'Assignments use your login account after an Officer assigns from inventory.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.inventory_2_outlined, color: colors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              n == 1 ? '1 asset assigned to you' : '$n assets assigned to you',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              user.email ?? user.uid,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ...mine.map((AssetItem asset) {
                final AssignmentRecord a = asset.assignment!;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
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
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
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
                                AssignmentLine(
                                  label: 'Assigned By',
                                  value: a.assignedBy,
                                ),
                              if (a.location.isNotEmpty)
                                AssignmentLine(
                                  label: 'Location',
                                  value: a.location,
                                ),
                                AssignmentLine(
                                  label: 'Assigned on',
                                  value: _formatDateTime(a.assignedAt),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                showAssetReturnBottomSheet(
                                  context,
                                  asset: asset,
                                );
                              },
                              icon: const Icon(
                                Icons.assignment_return_outlined,
                              ),
                              label: const Text('Return asset'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
