import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/group_scorecard.dart';
import '../models/ministry_group.dart';
import '../models/organization.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_rules_debug.dart';
import '../../widgets/group_brand_mark.dart';

/// Overall-admin scorecard for one group, such as Carroll – ARMOR.
class GroupScorecardScreen extends ConsumerWidget {
  const GroupScorecardScreen({
    super.key,
    required this.orgId,
    required this.group,
  });

  final String orgId;
  final MinistryGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final org = ref.watch(organizationProvider(orgId)).valueOrNull;
    final orgLogo = Organization.resolveLogoUrl(
      organizationLogoUrl: org?.resolvedLogoUrl,
      fallback: group.logoUrl,
    );
    final isSuperAdmin = ref.watch(isSuperAdminProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            GroupBrandMark(
              groupName: group.name,
              logoUrl: orgLogo,
              orgId: orgId,
              size: 32,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text('${group.name} scorecard')),
          ],
        ),
      ),
      body: isSuperAdmin.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AdminRulesDebugText(
          message: 'Could not confirm the overall admin:\n$error',
        ),
        data: (allowed) {
          if (!allowed) {
            return const AdminRulesDebugText(
              message:
                  'Only the overall admin can open this scorecard. '
                  'Group members do not see it.',
            );
          }
          final scoreAsync =
              ref.watch(groupScorecardProvider((orgId, group.id)));
          return scoreAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => AdminRulesDebugText(
              message: 'Could not load the scorecard:\n$error',
            ),
            data: (score) => _ScorecardBody(score: score),
          );
        },
      ),
    );
  }
}

class _ScorecardBody extends StatelessWidget {
  const _ScorecardBody({required this.score});

  final GroupScorecard score;

  @override
  Widget build(BuildContext context) {
    final when = DateFormat.yMMMd().add_jm();
    if (score.members.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No accepted members in this group yet.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Screen time is ${score.windowLabel.toLowerCase()}, saved while WWJD-DI '
          'is open. Visits before that save was in place still show 0. '
          'Gifts completed are every completion on the account. '
          'A member counts as logged in when their account has a sign-in '
          'or any Gift. People who have never signed in sort to the top.',
          style: TextStyle(color: Colors.grey.shade700, height: 1.4),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${score.memberCount} members · '
                  '${score.loggedInCount} logged in at least once',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Screen time (${score.windowLabel}): '
                  '${formatScorecardDuration(score.screenTimeSeconds)}',
                ),
                const SizedBox(height: 4),
                Text('Gifts completed (all time): ${score.giftsCompleted}'),
              ],
            ),
          ),
        ),
        if (!score.hasAnyUsage)
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 8),
            child: Text(
              'No usage yet. Screen time is saved while a member has WWJD-DI open. '
              'Completed Gifts already on an account still show below.',
            ),
          ),
        const SizedBox(height: 8),
        for (final member in score.members)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  if (member.email != null)
                    Text(
                      member.email!,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    member.hasLoggedIn
                        ? 'Logged in'
                        : 'Has not logged in',
                  ),
                  Text(
                    member.lastActive == null
                        ? 'Last active: —'
                        : 'Last active: ${when.format(member.lastActive!.toLocal())}',
                  ),
                  Text(
                    'Screen time (${score.windowLabel}): '
                    '${formatScorecardDuration(member.screenTimeSeconds)}',
                  ),
                  Text('Gifts completed (all time): ${member.giftsCompleted}'),
                  if (member.completions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final gift in member.completions)
                      Text(
                        gift.completedOn == null
                            ? gift.title
                            : '${gift.title} · ${DateFormat.yMMMd().format(gift.completedOn!.toLocal())}',
                        style: TextStyle(color: Colors.grey.shade800),
                      ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
