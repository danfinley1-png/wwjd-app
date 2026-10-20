import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/app_feedback.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_rules_debug.dart';

/// Platform-admin list of in-app feedback. Newest first. No public feed.
class AppFeedbackListScreen extends ConsumerWidget {
  const AppFeedbackListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSuperAdmin = ref.watch(isSuperAdminProvider).valueOrNull ?? false;
    if (!isSuperAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Feedback')),
        body: const Center(child: Text('Overall Admin access required.')),
      );
    }

    final feedbackAsync = ref.watch(appFeedbackListProvider);
    final names = ref.watch(appFeedbackNamesProvider).valueOrNull ?? const {};
    final when = DateFormat.yMMMd().add_jm();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Feedback'),
        centerTitle: true,
      ),
      body: feedbackAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AdminRulesDebugText(message: 'Could not load feedback.\n$e'),
        data: (items) {
              if (items.isEmpty) {
                return const Center(child: Text('No feedback yet.'));
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Notes sent from the app. Screen is a name only. '
                    'Questions and replies are not stored here.',
                    style: TextStyle(color: Colors.grey.shade700, height: 1.45),
                  ),
                  const SizedBox(height: 16),
                  for (final item in items)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${when.format(item.createdAt.toLocal())} · ${item.type.label}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.screen == null ? 'Screen: —' : 'Screen: ${item.screen}',
                            ),
                            const SizedBox(height: 6),
                            Text(item.note, style: const TextStyle(height: 1.4)),
                            const SizedBox(height: 8),
                            Text(
                              _who(item, names),
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
        },
      ),
    );
  }

  static String _who(AppFeedback item, Map<String, String> names) {
    final name = names[item.uid];
    if (name != null && name.isNotEmpty) return name;
    return item.uid;
  }
}
