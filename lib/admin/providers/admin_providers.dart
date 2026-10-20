import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firestore_resilience.dart';
import '../../core/providers/app_providers.dart';
import '../../models/app_feedback.dart';
import '../../models/product_feedback.dart';
import '../../models/saint_video.dart';
import '../../core/services/service_hour_entry_service.dart';
import '../config/admin_config.dart';
import '../models/admin_role.dart';
import '../models/group_membership_invite.dart';
import '../models/ministry_group.dart';
import '../models/organization.dart';
import '../models/organization_invite.dart';
import '../models/organization_membership.dart';
import '../services/admin_access_service.dart';
import '../models/group_scorecard.dart';
import '../services/group_gift_service.dart';
import '../services/group_scorecard_service.dart';
import '../models/group_gift.dart';
import '../services/group_invite_service.dart';
import '../services/group_schedule_service.dart';
import '../models/group_schedule.dart';
import '../models/org_calendar_schedule.dart';
import '../services/organization_service.dart';
import '../utils/group_gift_share_access.dart';
import '../services/org_logo_service.dart';
import '../services/org_calendar_service.dart';
import '../services/platform_admin_service.dart';
import '../services/service_project_service.dart';
import '../services/usage_report_service.dart';
import '../services/user_directory_service.dart';
import '../services/question_theme_report_service.dart';
import '../models/service_hours.dart';

final organizationServiceProvider = Provider<OrganizationService>((ref) {
  return OrganizationService();
});

final orgLogoServiceProvider = Provider<OrgLogoService>((ref) {
  return OrgLogoService();
});

final platformAdminServiceProvider = Provider<PlatformAdminService>((ref) {
  return PlatformAdminService();
});

final usageReportServiceProvider = Provider<UsageReportService>((ref) {
  return UsageReportService();
});

final userDirectoryServiceProvider = Provider<UserDirectoryService>((ref) {
  return UserDirectoryService();
});

final questionThemeReportServiceProvider =
    Provider<QuestionThemeReportService>((ref) {
  return QuestionThemeReportService();
});

final appFeedbackListProvider = StreamProvider<List<AppFeedback>>((ref) {
  if (ref.watch(isSuperAdminProvider).valueOrNull != true) {
    return Stream.value(const <AppFeedback>[]);
  }
  return ref.watch(appFeedbackServiceProvider).watchAll();
});

final appFeedbackNamesProvider = FutureProvider<Map<String, String>>((ref) async {
  if (ref.watch(isSuperAdminProvider).valueOrNull != true) return const {};
  try {
    final directory = await ref.watch(userDirectoryServiceProvider).fetchDirectory();
    final names = <String, String>{};
    for (final user in directory.users) {
      final name = user.displayName.trim();
      if (user.uid.isNotEmpty && name.isNotEmpty) names[user.uid] = name;
    }
    return names;
  } catch (_) {
    return const {};
  }
});

final productFeedbackListProvider =
    StreamProvider<List<ProductFeedback>>((ref) {
  if (ref.watch(isSuperAdminProvider).valueOrNull != true) {
    return Stream.value(const <ProductFeedback>[]);
  }
  return ref.watch(productFeedbackServiceProvider).watchFeedback();
});

final replyHelpfulVotesProvider =
    StreamProvider<List<ReplyHelpfulVote>>((ref) {
  if (ref.watch(isSuperAdminProvider).valueOrNull != true) {
    return Stream.value(const <ReplyHelpfulVote>[]);
  }
  return ref.watch(productFeedbackServiceProvider).watchHelpfulVotes();
});

final adminSaintsProvider = StreamProvider<List<SaintEntry>>((ref) {
  if (ref.watch(isSuperAdminProvider).valueOrNull != true) {
    return Stream.value(const <SaintEntry>[]);
  }
  return ref.watch(saintsServiceProvider).watchAll();
});

final groupInviteServiceProvider = Provider<GroupInviteService>((ref) {
  return GroupInviteService();
});

final groupScheduleServiceProvider = Provider<GroupScheduleService>((ref) {
  return GroupScheduleService();
});

final groupGiftServiceProvider = Provider<GroupGiftService>((ref) {
  return GroupGiftService();
});

final orgCalendarServiceProvider = Provider<OrgCalendarService>((ref) {
  return OrgCalendarService();
});

final serviceProjectServiceProvider = Provider<ServiceProjectService>((ref) {
  return ServiceProjectService();
});

final organizationServiceProjectsProvider =
    StreamProvider.family<List<ServiceProject>, String>((ref, orgId) {
  ref.watch(authStateProvider);
  return ref.watch(serviceProjectServiceProvider).watchForOrganization(orgId);
});

/// Active service projects assigned to the signed-in user's accepted orgs/groups.
///
/// User mode previously never queried [ServiceProject.collection] — only Admin
/// used [organizationServiceProjectsProvider].
final memberAssignedServiceProjectsProvider =
    StreamProvider<List<ServiceProject>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(const []);

  final orgsAsync = ref.watch(memberOrganizationsProvider);
  if (orgsAsync.isLoading) {
    return Stream<List<ServiceProject>>.multi((_) {});
  }
  if (orgsAsync.hasError) {
    return Stream.error(
      orgsAsync.error!,
      orgsAsync.stackTrace ?? StackTrace.current,
    );
  }

  final orgs = orgsAsync.valueOrNull ?? const [];
  if (orgs.isEmpty) return Stream.value(const []);

  final profileGroups =
      ref.watch(profileGroupMembershipsProvider).valueOrNull ?? const [];

  final scopes = [
    for (final org in orgs)
      MemberServiceProjectScope(
        orgId: org.id,
        groupIds: {
          ...?ref.watch(organizationMembershipProvider(org.id)).valueOrNull?.groupIds,
          for (final group in profileGroups)
            if (group.organizationId == org.id) group.groupId,
        }.toList(),
      ),
  ];

  return ref
      .watch(serviceProjectServiceProvider)
      .watchAssignedActiveForMember(scopes);
});

final serviceHourEntryServiceProvider = Provider<ServiceHourEntryService>((ref) {
  return ServiceHourEntryService();
});

/// The signed-in member's own hour entries across projects (Done tab).
final memberHourEntriesProvider = StreamProvider<List<ServiceHourEntry>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(serviceHourEntryServiceProvider).watchMine();
});

final serviceProjectByIdProvider =
    FutureProvider.family<ServiceProject?, String>((ref, projectId) {
  ref.watch(authStateProvider);
  return ref.watch(serviceProjectServiceProvider).getById(projectId);
});

/// The signed-in member's own hour entries for one project.
final memberProjectHourEntriesProvider =
    StreamProvider.family<List<ServiceHourEntry>, String>((ref, projectId) {
  ref.watch(authStateProvider);
  return ref
      .watch(serviceHourEntryServiceProvider)
      .watchMineForProject(projectId);
});

final memberProposedServiceProjectsProvider =
    StreamProvider<List<ServiceProject>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(serviceProjectServiceProvider).watchProposedByCurrentUser();
});

final userProvisioningServiceProvider = Provider<UserProvisioningService>((ref) {
  return UserProvisioningService();
});

final adminAccessServiceProvider = Provider<AdminAccessService>((ref) {
  return AdminAccessService();
});

final isSuperAdminProvider = StreamProvider<bool>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(platformAdminServiceProvider).watchIsSuperAdmin();
});

/// Whether the current user may enter the Admin area (leaders, bootstrap, invites).
final adminAccessStatusProvider = FutureProvider<AdminAccessStatus>((ref) async {
  if (!ref.watch(adminLayerEnabledProvider)) {
    return AdminAccessStatus.memberOnly;
  }
  ref.watch(authStateProvider);
  return ref.watch(adminAccessServiceProvider).evaluateAccess();
});

final adminLayerEnabledProvider = Provider<bool>((ref) {
  return AdminConfig.adminLayerEnabled;
});

final userOrganizationsProvider = StreamProvider<List<Organization>>((ref) {
  if (!ref.watch(adminLayerEnabledProvider)) {
    return Stream.value(const []);
  }
  ref.watch(authStateProvider);
  final isSuperAdmin = ref.watch(isSuperAdminProvider).valueOrNull ?? false;
  final service = ref.watch(organizationServiceProvider);
  if (isSuperAdmin) {
    return service.watchAllOrganizations();
  }
  return service.watchOrganizationsForCurrentUser();
});

/// Organizations the signed-in user has joined — not the full platform list.
final memberOrganizationsProvider = StreamProvider<List<Organization>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(organizationServiceProvider).watchOrganizationsForCurrentUser();
});

@immutable
class OrgMemberCalendarKey {
  const OrgMemberCalendarKey({
    required this.orgId,
    required this.groupKey,
  });

  final String orgId;
  final String groupKey;

  @override
  bool operator ==(Object other) {
    return other is OrgMemberCalendarKey &&
        other.orgId == orgId &&
        other.groupKey == groupKey;
  }

  @override
  int get hashCode => Object.hash(orgId, groupKey);
}

final orgCalendarScheduleAdminProvider =
    StreamProvider.family<OrgCalendarSchedule, String>((ref, orgId) {
  ref.watch(authStateProvider);
  return ref.watch(orgCalendarServiceProvider).watchScheduleForAdmin(orgId);
});

final memberOrgCalendarScheduleProvider = StreamProvider.family<
    OrgCalendarSchedule, OrgMemberCalendarKey>((ref, key) {
  ref.watch(authStateProvider);
  final groupIds =
      key.groupKey.isEmpty ? const <String>[] : key.groupKey.split(',');
  return ref.watch(orgCalendarServiceProvider).watchScheduleForMember(
        orgId: key.orgId,
        groupIds: groupIds,
      );
});

final pendingOrgInvitesProvider =
    StreamProvider<List<OrganizationInvite>>((ref) {
  if (!ref.watch(adminLayerEnabledProvider)) {
    return Stream.value(const []);
  }
  ref.watch(authStateProvider);
  return ref
      .watch(organizationServiceProvider)
      .watchPendingInvitesForCurrentUser();
});

/// Pending organization invitations for My Profile (email-based delivery).
final pendingOrgInvitesForUserProvider =
    StreamProvider<List<OrganizationInvite>>((ref) {
  final auth = ref.watch(authServiceProvider);
  return auth.authStateChanges.asyncExpand((user) {
    final email = user?.email;
    if (email == null || email.isEmpty) {
      return Stream.value(const <OrganizationInvite>[]);
    }
    return firestoreStreamWithFallback(
      ref.read(organizationServiceProvider).watchPendingOrgInvitesForEmail(email),
      const [],
      debugLabel: 'pendingOrgInvites',
    );
  });
});

final pendingProfileInviteCountProvider = Provider<int>((ref) {
  final orgCount =
      ref.watch(pendingOrgInvitesForUserProvider).valueOrNull?.length ?? 0;
  final groupCount =
      ref.watch(pendingGroupInvitesForUserProvider).valueOrNull?.length ?? 0;
  return orgCount + groupCount;
});

final hasPendingInvitesProvider = Provider<bool>((ref) {
  final invites = ref.watch(pendingOrgInvitesProvider).valueOrNull ?? const [];
  return invites.isNotEmpty;
});

final isOrgAdminProvider = Provider<bool>((ref) {
  final orgs = ref.watch(userOrganizationsProvider).valueOrNull ?? const [];
  if (orgs.isEmpty) return false;
  // Detailed per-org role is resolved in organizationMembershipProvider.
  return ref.watch(adminLayerEnabledProvider);
});

/// Legacy — Admin is not linked from the personal sidebar.
@Deprecated('Admin entry is via /admin/sign-in only')
final canAccessAdminLayerProvider = Provider<bool>((ref) => false);

final organizationProvider =
    StreamProvider.family<Organization?, String>((ref, orgId) {
  ref.watch(authStateProvider);
  return ref.watch(organizationServiceProvider).watchOrganization(orgId);
});

final organizationMembershipProvider =
    StreamProvider.family<OrganizationMembership?, String>((ref, orgId) {
  ref.watch(authStateProvider);
  return ref.watch(organizationServiceProvider).watchMembership(orgId: orgId);
});

final organizationMembersProvider =
    StreamProvider.family<List<OrganizationMembership>, String>((ref, orgId) {
  return ref.watch(organizationServiceProvider).watchMembers(orgId);
});

final organizationGroupsProvider =
    StreamProvider.family<List<MinistryGroup>, String>((ref, orgId) {
  return ref.watch(organizationServiceProvider).watchGroups(orgId);
});

final organizationInvitesProvider =
    StreamProvider.family<List<OrganizationInvite>, String>((ref, orgId) {
  return ref.watch(organizationServiceProvider).watchInvitesForOrganization(orgId);
});

final organizationGroupInvitesProvider =
    StreamProvider.family<List<GroupMembershipInvite>, String>((ref, orgId) {
  return ref.watch(groupInviteServiceProvider).watchOrgGroupInvites(orgId);
});

typedef OrgGroupKey = (String orgId, String groupId);

final organizationGroupSchedulesProvider =
    StreamProvider.family<List<GroupSchedule>, OrgGroupKey>((ref, key) {
  final (orgId, groupId) = key;
  return ref.watch(groupScheduleServiceProvider).watchSchedules(
        orgId: orgId,
        groupId: groupId,
      );
});

final organizationGroupGiftsProvider =
    StreamProvider.family<List<GroupGift>, OrgGroupKey>((ref, key) {
  final (orgId, groupId) = key;
  return ref.watch(groupGiftServiceProvider).watchGifts(
        orgId: orgId,
        groupId: groupId,
      );
});

final groupScorecardServiceProvider = Provider<GroupScorecardService>((ref) {
  return GroupScorecardService();
});

/// Overall admin only. Login, screen time, and completed Gifts for one group.
final groupScorecardProvider =
    FutureProvider.family<GroupScorecard, OrgGroupKey>((ref, key) async {
  if (ref.watch(isSuperAdminProvider).valueOrNull != true) {
    throw StateError('Only the overall admin can open this scorecard.');
  }
  final (orgId, groupId) = key;
  return ref.read(groupScorecardServiceProvider).load(
        orgId: orgId,
        groupId: groupId,
        groupName: '',
      );
});

/// Every group Gift in one organization. Overall administrator only.
final organizationAllGiftsProvider =
    FutureProvider.family<List<OrganizationGiftEntry>, String>((ref, orgId) async {
  if (ref.watch(isSuperAdminProvider).valueOrNull != true) return const [];
  return ref.watch(groupGiftServiceProvider).loadGiftsForOrganization(orgId);
});

final pendingGroupInvitesForUserProvider =
    StreamProvider<List<GroupMembershipInvite>>((ref) {
  final auth = ref.watch(authServiceProvider);
  return auth.authStateChanges.asyncExpand((user) {
    if (user == null) {
      return Stream.value(const <GroupMembershipInvite>[]);
    }
    return firestoreStreamWithFallback(
      ref.read(groupInviteServiceProvider).watchPendingInvitesForUid(user.uid),
      const [],
      debugLabel: 'pendingGroupInvites',
    );
  });
});

/// True when the current user may view Pastoral Insights for [orgId].
final canViewOrgInsightsProvider = Provider.family<bool, String>((ref, orgId) {
  if (ref.watch(isSuperAdminProvider).valueOrNull == true) return true;
  final membership =
      ref.watch(organizationMembershipProvider(orgId)).valueOrNull;
  return membership?.role.canViewPastoralInsights ?? false;
});

/// True when the current user is an org administrator for [orgId].
final isOrganizationAdminProvider = Provider.family<bool, String>((ref, orgId) {
  if (ref.watch(isSuperAdminProvider).valueOrNull == true) return true;

  final membership =
      ref.watch(organizationMembershipProvider(orgId)).valueOrNull;
  if (membership?.role.canManageOrganization == true) return true;

  final org = ref.watch(organizationProvider(orgId)).valueOrNull;
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  return org != null && uid != null && org.createdByUid == uid;
});

/// True when the current user may create or edit groups for [orgId].
final canManageOrgGroupsProvider = Provider.family<bool, String>((ref, orgId) {
  if (ref.watch(isSuperAdminProvider).valueOrNull == true) return true;

  final membership =
      ref.watch(organizationMembershipProvider(orgId)).valueOrNull;
  if (membership?.role.canManageGroups == true) return true;

  final org = ref.watch(organizationProvider(orgId)).valueOrNull;
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  return org != null && uid != null && org.createdByUid == uid;
});

/// True when the current user may create, edit, or share Gifts for a group.
final canManageGroupGiftsProvider =
    Provider.family<bool, OrgGroupKey>((ref, key) {
  final (orgId, groupId) = key;
  if (ref.watch(isOrganizationAdminProvider(orgId))) return true;

  final membership =
      ref.watch(organizationMembershipProvider(orgId)).valueOrNull;
  return GroupGiftShareAccess.canManageGroupGifts(
    isOrgAdmin: false,
    role: membership?.role,
    memberGroupIds: membership?.groupIds ?? const [],
    groupId: groupId,
  );
});

/// Map of group id → display name for insights filters.
final organizationGroupLabelsProvider =
    Provider.family<Map<String, String>, String>((ref, orgId) {
  final groups = ref.watch(organizationGroupsProvider(orgId)).valueOrNull ?? const [];
  return {for (final g in groups) g.id: g.name};
});

/// Distinct age bands configured on org groups.
final organizationAgeBandsProvider =
    Provider.family<List<String>, String>((ref, orgId) {
  final groups = ref.watch(organizationGroupsProvider(orgId)).valueOrNull ?? const [];
  final bands = groups
      .map((g) => g.ageBand?.trim())
      .whereType<String>()
      .where((b) => b.isNotEmpty)
      .toSet()
      .toList()
    ..sort();
  return bands;
});

/// Roles the current user holds in at least one organization.
final userAdminRolesProvider = Provider<Set<AdminRole>>((ref) {
  // Lightweight summary — full membership per org uses organizationMembershipProvider.
  final orgs = ref.watch(userOrganizationsProvider).valueOrNull ?? const [];
  if (orgs.isEmpty) return {};
  // Membership streams are per-org; for sidebar badge we infer from index docs via org list + first membership fetch is heavy.
  // Consumers needing exact role should watch organizationMembershipProvider(orgId).
  return {AdminRole.orgAdmin, AdminRole.groupLeader, AdminRole.member};
});
