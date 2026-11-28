import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';

import 'package:splitmitra/core/constants/group_icons.dart';
import 'package:splitmitra/core/security/biometric_guard.dart';
import 'package:splitmitra/features/expenses/repository/expense_repository.dart';
import 'package:splitmitra/features/groups/repository/group_repository.dart';
import 'package:splitmitra/services/analytics_service.dart';

import '../cubit/group_detail_cubit.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/constants/expense_categories.dart';
import '../../auth/bloc/auth_bloc.dart';

class GroupDetailScreen extends StatelessWidget {
  final String groupId;

  const GroupDetailScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<GroupDetailCubit>(
      create: (_) => getIt<GroupDetailCubit>()..watchGroup(groupId),
      child: const _GroupDetailView(),
    );
  }
}

class _GroupDetailView extends StatelessWidget {
  const _GroupDetailView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GroupDetailCubit, GroupDetailState>(
      builder: (context, state) {
        if (state.status == GroupDetailStatus.loading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (state.status == GroupDetailStatus.notFound ||
            state.status == GroupDetailStatus.error) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text('group_not_found'.tr())),
          );
        }

        final group = state.group!;
        final currentUserId = getIt<AuthBloc>().state.user?.uid ?? '';
        final myBalance = state.netBalances[currentUserId] ?? 0.0;
        final isSettled = myBalance.abs() < 0.01;
        final isPositive = myBalance > 0;
        final appColors = Theme.of(context).extension<AppColors>()!;
        final colors = Theme.of(context).colorScheme;
        final totalExpenses = state.expenses.fold<double>(
          0,
          (sum, expense) => sum + expense.amount,
        );

        String nameFor(String uid) {
          final member = state.members.firstWhere(
            (m) => m['uid'] == uid,
            orElse: () => {'name': '?'},
          );
          final name = member['name'] as String?;
          if (name != null && name.trim().isNotEmpty) return name;
          return member['email'] as String? ?? '?';
        }

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                _GroupEmoji(emoji: group.emoji ?? GroupIcons.defaultIcon),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    group.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'insights'.tr(),
                icon: const Icon(Icons.insights_rounded),
                onPressed: () => context.pushNamed(
                  AppRoutes.insightsName,
                  pathParameters: {'groupId': group.id},
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'More options',
                onSelected: (value) async {
                  if (value == 'delete') {
                    final allowed = await BiometricGuard.checkAccess(
                      reason: 'Authenticate to delete this group',
                    );
                    if (!allowed || !context.mounted) return;
                    _confirmDeleteGroup(context, group.id);
                  } else if (value == 'leave') {
                    _confirmLeaveGroup(context, group.id, currentUserId);
                  }
                },
                itemBuilder: (context) {
                  final isCreator = currentUserId == group.createdBy;
                  return [
                    if (!isCreator)
                      PopupMenuItem(
                        value: 'leave',
                        child: Row(
                          children: [
                            const Icon(Icons.exit_to_app_rounded),
                            const SizedBox(width: 10),
                            Text('leave_group'.tr()),
                          ],
                        ),
                      ),
                    if (isCreator)
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, color: colors.error),
                            const SizedBox(width: 10),
                            Text(
                              'delete_group'.tr(),
                              style: TextStyle(color: colors.error),
                            ),
                          ],
                        ),
                      ),
                  ];
                },
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _BalanceCard(
                    balance: myBalance,
                    isSettled: isSettled,
                    isPositive: isPositive,
                    totalExpenses: totalExpenses,
                    expenseCount: state.expenses.length,
                    appColors: appColors,
                  ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.04),
                  const SizedBox(height: 18),

                  if (state.dueRecurringExpenses.isNotEmpty)
                    _RecurringNotice(
                      count: state.dueRecurringExpenses.length,
                    ).animate().fadeIn(),

                  if (state.settlements.isNotEmpty) ...[
                    _SectionHeader(
                      title: 'suggested_settlements'.tr(),
                      subtitle: 'Recommended payments',
                    ),
                    const SizedBox(height: 10),
                    ...state.settlements.asMap().entries.map((entry) {
                      final index = entry.key;
                      final settlement = entry.value;
                      return _SettlementCard(
                            fromName: nameFor(settlement.fromUserId),
                            toName: nameFor(settlement.toUserId),
                            amount: settlement.amount,
                          )
                          .animate()
                          .fadeIn(delay: (80 * index).ms)
                          .slideY(begin: 0.03);
                    }),
                    const SizedBox(height: 22),
                  ],

                  _SectionHeader(
                    title: 'members'.tr(),
                    subtitle: '${state.members.length} members',
                  ),
                  const SizedBox(height: 10),
                  ...state.members.asMap().entries.map((entry) {
                    final index = entry.key;
                    final member = entry.value;
                    final memberId = member['uid'] as String? ?? '';
                    final isYou = memberId == currentUserId;
                    final isCreator = memberId == group.createdBy;
                    final currentUserIsCreator =
                        currentUserId == group.createdBy;
                    final balance = state.netBalances[memberId];

                    return _MemberCard(
                          member: member,
                          balance: balance,
                          isYou: isYou,
                          isCreator: isCreator,
                          canRemove:
                              currentUserIsCreator && !isYou && !isCreator,
                          onRemove: () => _confirmRemoveMember(
                            context,
                            group.id,
                            memberId,
                            member['name'] as String? ?? '',
                          ),
                        )
                        .animate()
                        .fadeIn(delay: (50 * index).ms)
                        .slideY(begin: 0.02);
                  }),
                  const SizedBox(height: 24),

                  _SectionHeader(
                    title: 'expenses'.tr(),
                    subtitle: state.expenses.isEmpty
                        ? 'No transactions yet'
                        : '${state.expenses.length} transactions · ₹${totalExpenses.toStringAsFixed(2)}',
                  ),
                  const SizedBox(height: 10),

                  if (state.expenses.isEmpty)
                    _EmptyExpenses(
                      onAdd: () => _openAddExpense(
                        context,
                        group.id,
                        group.name,
                        state.members,
                        currentUserId,
                      ),
                    )
                  else
                    ...state.expenses.asMap().entries.map((entry) {
                      final index = entry.key;
                      final expense = entry.value;
                      return _ExpenseCard(
                        expense: expense,
                        payerName: nameFor(expense.paidBy),
                        onDelete: () =>
                            _deleteExpense(context, group.id, expense.id),
                      ).animate().fadeIn(delay: (40 * index).ms);
                    }),
                ],
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openAddExpense(
              context,
              group.id,
              group.name,
              state.members,
              currentUserId,
            ),
            icon: const Icon(Icons.add_rounded),
            label: Text('add_expense'.tr()),
          ).animate().scale(delay: 250.ms, curve: Curves.easeOutBack),
        );
      },
    );
  }

  void _openAddExpense(
    BuildContext context,
    String groupId,
    String groupName,
    List<Map<String, dynamic>> members,
    String uid,
  ) {
    if (uid.isEmpty) return;
    context.pushNamed(
      AppRoutes.addExpenseName,
      pathParameters: {'groupId': groupId},
      extra: {'groupName': groupName, 'members': members, 'currentUserId': uid},
    );
  }

  Future<void> _deleteExpense(
    BuildContext context,
    String groupId,
    String expenseId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete expense?'),
        content: const Text('This expense will be removed from the group.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('cancel'.tr()),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final allowed = await BiometricGuard.checkAccess(
      reason: 'Authenticate to delete this expense',
    );
    if (!allowed || !context.mounted) return;

    await getIt<ExpenseRepository>().deleteExpense(groupId, expenseId);
  }

  void _confirmDeleteGroup(BuildContext context, String groupId) {
    final errorColor = Theme.of(context).colorScheme.error;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('delete_group'.tr()),
        content: Text('delete_group_confirm'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              context.goNamed(AppRoutes.homeName);
              await getIt<GroupRepository>().deleteGroup(groupId);
              getIt<AnalyticsService>().logGroupDeleted();
            },
            child: Text('delete'.tr(), style: TextStyle(color: errorColor)),
          ),
        ],
      ),
    );
  }

  void _confirmRemoveMember(
    BuildContext context,
    String groupId,
    String memberId,
    String memberName,
  ) {
    final errorColor = Theme.of(context).colorScheme.error;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('remove_member'.tr()),
        content: Text('remove_member_confirm'.tr(args: [memberName])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await getIt<GroupRepository>().removeMemberFromGroup(
                groupId,
                memberId,
              );
              getIt<AnalyticsService>().logMemberRemoved();
            },
            child: Text('remove'.tr(), style: TextStyle(color: errorColor)),
          ),
        ],
      ),
    );
  }

  void _confirmLeaveGroup(BuildContext context, String groupId, String userId) {
    final errorColor = Theme.of(context).colorScheme.error;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('leave_group'.tr()),
        content: Text('leave_group_confirm'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              context.goNamed(AppRoutes.homeName);
              await getIt<GroupRepository>().leaveGroup(groupId, userId);
              getIt<AnalyticsService>().logGroupLeft();
            },
            child: Text('leave'.tr(), style: TextStyle(color: errorColor)),
          ),
        ],
      ),
    );
  }
}

class _GroupEmoji extends StatelessWidget {
  final String emoji;
  const _GroupEmoji({required this.emoji});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(emoji, style: const TextStyle(fontSize: 21)),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final double balance;
  final bool isSettled;
  final bool isPositive;
  final double totalExpenses;
  final int expenseCount;
  final AppColors appColors;

  const _BalanceCard({
    required this.balance,
    required this.isSettled,
    required this.isPositive,
    required this.totalExpenses,
    required this.expenseCount,
    required this.appColors,
  });

  @override
  Widget build(BuildContext context) {
    final label = isSettled
        ? 'All settled'
        : isPositive
        ? 'you_are_owed'.tr()
        : 'you_owe'.tr();
    final amountColor = isSettled ? Colors.white : Colors.white;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [appColors.cardGradientStart, appColors.cardGradientEnd],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: appColors.cardGradientStart.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isSettled
                    ? Icons.check_circle_outline_rounded
                    : isPositive
                    ? Icons.south_west_rounded
                    : Icons.north_east_rounded,
                color: Colors.white.withValues(alpha: 0.9),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '₹${balance.abs().toStringAsFixed(2)}',
            style: TextStyle(
              color: amountColor,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 18),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.18)),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.receipt_long_rounded,
                size: 17,
                color: Colors.white70,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  expenseCount == 0
                      ? 'no_expenses_yet'.tr()
                      : 'group_total'.tr(
                          args: [totalExpenses.toStringAsFixed(2)],
                        ),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                  ),
                ),
              ),
              if (expenseCount > 0)
                Text(
                  '$expenseCount ${expenseCount == 1 ? 'expense' : 'expenses'}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecurringNotice extends StatelessWidget {
  final int count;
  const _RecurringNotice({required this.count});

  @override
  Widget build(BuildContext context) {
    final warning = Theme.of(context).extension<AppColors>()!.warning;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: warning.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: warning.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.notifications_active_rounded, color: warning),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'recurring_due'.tr(args: [count.toString()]),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _SectionHeader({required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Text(
            title,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        if (subtitle != null)
          Flexible(
            child: Text(
              subtitle!,
              textAlign: TextAlign.end,
              style: textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _SettlementCard extends StatelessWidget {
  final String fromName;
  final String toName;
  final double amount;

  const _SettlementCard({
    required this.fromName,
    required this.toName,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.arrow_forward_rounded, color: colors.primary),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$fromName → $toName',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '$fromName pays $toName',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: TextStyle(
              color: colors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final Map<String, dynamic> member;
  final double? balance;
  final bool isYou;
  final bool isCreator;
  final bool canRemove;
  final VoidCallback onRemove;

  const _MemberCard({
    required this.member,
    required this.balance,
    required this.isYou,
    required this.isCreator,
    required this.canRemove,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final appColors = Theme.of(context).extension<AppColors>()!;
    final name = (member['name'] as String?)?.trim();
    final displayName = (name != null && name.isNotEmpty)
        ? name
        : member['email'] ?? 'Member';
    final initial = displayName.toString().trim().isEmpty
        ? '?'
        : displayName.toString().trim()[0].toUpperCase();
    final settled = balance == null || balance!.abs() < 0.01;

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: colors.primary.withValues(alpha: 0.12),
            child: Text(
              initial,
              style: TextStyle(
                color: colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isYou
                            ? '$displayName (${'you'.tr()})'
                            : displayName.toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (isCreator) ...[
                      const SizedBox(width: 5),
                      Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: appColors.warning,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  isCreator
                      ? 'Group creator'
                      : isYou
                      ? 'You'
                      : 'Member',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (balance != null)
            _MemberBalance(balance: balance!, settled: settled),
          if (canRemove)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'remove_member'.tr(),
              icon: Icon(
                Icons.person_remove_outlined,
                size: 19,
                color: colors.error,
              ),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _MemberBalance extends StatelessWidget {
  final double balance;
  final bool settled;

  const _MemberBalance({required this.balance, required this.settled});

  @override
  Widget build(BuildContext context) {
    final appColors = Theme.of(context).extension<AppColors>()!;
    final color = settled
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : balance > 0
        ? appColors.positive
        : appColors.negative;
    final text = settled
        ? 'Settled'
        : balance > 0
        ? '+₹${balance.toStringAsFixed(0)}'
        : '-₹${balance.abs().toStringAsFixed(0)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ExpenseCard extends StatelessWidget {
  final dynamic expense;
  final String payerName;
  final VoidCallback onDelete;

  const _ExpenseCard({
    required this.expense,
    required this.payerName,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 12),
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              ExpenseCategories.iconForId(expense.category),
              color: colors.primary,
              size: 21,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'paid_by_name'.tr(args: [payerName]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '₹${expense.amount.toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          PopupMenuButton<String>(
            tooltip: 'Expense options',
            onSelected: (value) {
              if (value == 'delete') onDelete();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: colors.error),
                    const SizedBox(width: 8),
                    Text('delete'.tr(), style: TextStyle(color: colors.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyExpenses extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyExpenses({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 18),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              size: 30,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'no_expenses_added'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            'Start adding shared expenses to see balances here.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: Padding(
              padding: EdgeInsets.only(right: 5),
              child: Text('add_expense'.tr()),
            ),
          ),
        ],
      ),
    );
  }
}
