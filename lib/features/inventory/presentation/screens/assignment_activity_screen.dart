import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ims/features/inventory/data/asset_firestore_service.dart';
import 'package:ims/features/inventory/domain/models/assignment_activity.dart';

/// Shared timeline: every Officer assignment (assign by → assign to) for all users.
class AssignmentActivityScreen extends StatelessWidget {
  const AssignmentActivityScreen({super.key});

  String _formatDateTime(int assignedAtMs) {
    final DateTime dt =
        DateTime.fromMillisecondsSinceEpoch(assignedAtMs, isUtc: false);
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }

  String _assetTitle(AssignmentActivity a) {
    final String t = a.assetType.trim();
    final String c = a.assetCompany.trim();
    if (t.isEmpty && c.isEmpty) {
      return 'Asset';
    }
    if (t.isEmpty) {
      return c;
    }
    if (c.isEmpty) {
      return t;
    }
    return '$t · $c';
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final AssetFirestoreService service = AssetFirestoreService();

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Assignment activity')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Sign in to see assignment history.'),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assignment activity'),
      ),
      body: StreamBuilder<List<AssignmentActivity>>(
        stream: service.watchAssignmentActivities(),
        builder: (
          BuildContext context,
          AsyncSnapshot<List<AssignmentActivity>> snapshot,
        ) {
          if (snapshot.hasError) {
            final Object err = snapshot.error!;
            String message = 'Could not load activity.';
            if (err is FirebaseException && err.code == 'permission-denied') {
              message =
                  'Firestore blocked assignment history (permission denied).\n\n'
                  'Fix: Firebase Console → Firestore → Rules → paste the full '
                  'firestore.rules file from this project (including the '
                  'assignment_activities block) → Publish.\n\n'
                  'Or run: firebase deploy --only firestore:rules';
            } else if (err is FirebaseException) {
              message =
                  'Could not load: ${err.message ?? err.code}';
            }
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<AssignmentActivity> items =
              snapshot.data ?? <AssignmentActivity>[];

          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No assignment activity yet.\n'
                  'When an Officer assigns an asset, it will appear here for everyone.',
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

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            itemCount: items.length,
            separatorBuilder:
                (BuildContext context, int index) => const SizedBox(height: 8),
            itemBuilder: (BuildContext context, int index) {
              final AssignmentActivity a = items[index];
              final bool hasLocation = a.location.trim().isNotEmpty;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _assetTitle(a),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text.rich(
                        TextSpan(
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurface,
                          ),
                          children: <InlineSpan>[
                            TextSpan(
                              text: a.assignedByName.trim().isEmpty
                                  ? 'Officer'
                                  : a.assignedByName.trim(),
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            TextSpan(
                              text: ' assigned to ',
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                            TextSpan(
                              text: a.assignedToName.trim().isEmpty
                                  ? a.assignedToUid
                                  : a.assignedToName.trim(),
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      if (hasLocation) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          'Location: ${a.location.trim()}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        _formatDateTime(a.assignedAtMs),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.outline,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
