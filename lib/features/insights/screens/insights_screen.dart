import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:splitmitra/widgets/ui_kit.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:splitmitra/core/constants/expense_categories.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/theme/app_theme.dart';
import 'package:splitmitra/features/insights/cubit/insights_cubit.dart';
import 'package:splitmitra/services/analytics_service.dart';

class InsightsScreen extends StatelessWidget {
  final String groupId;
  const InsightsScreen({super.key, required this.groupId});
  @override
  Widget build(BuildContext context) {
    return BlocProvider<InsightsCubit>(
      create: (_) => getIt<InsightsCubit>()..watchInsights(groupId),
      child: const _InsightsView(),
    );
  }
}

class _InsightsView extends StatelessWidget {
  const _InsightsView();

  @override
  Widget build(BuildContext context) {
    getIt<AnalyticsService>().logInsightsViewed();
    final appColors = Theme.of(context).extension<AppColors>()!;
    final chartColors = appColors.chartPalette;

    return Scaffold(
      appBar: AppBar(title: Text('insights'.tr())),
      body: BlocBuilder<InsightsCubit, InsightsState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.breakdown.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsetsGeometry.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SoftIcon(
                      icon: Icons.pie_chart_rounded,
                      size: 80,
                      radius: 40,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'no_data_for_insights'.tr(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'total_spent'.tr().toUpperCase(),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '₹${state.totalSpent.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                      ).animate().fadeIn(duration: 400.ms),
                      const SizedBox(height: 12),
                      SizedBox(
                            height: 220,
                            child: PieChart(
                              PieChartData(
                                sectionsSpace: 3,
                                centerSpaceRadius: 56,
                                sections: List.generate(state.breakdown.length, (
                                  index,
                                ) {
                                  final item = state.breakdown[index];
                                  final color =
                                      chartColors[index % chartColors.length];
                                  return PieChartSectionData(
                                    color: color,
                                    value: item.totalAmount,
                                    title:
                                        '${item.percentage.toStringAsFixed(0)}%',
                                    radius: 52,
                                    titleStyle: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  );
                                }),
                              ),
                            ),
                          )
                          .animate()
                          .fadeIn(delay: 200.ms, duration: 500.ms)
                          .scale(
                            begin: const Offset(0.85, 0.85),
                            end: const Offset(1, 1),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                Text(
                  'by_category'.tr(),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),

                ...List.generate(state.breakdown.length, (index) {
                  final item = state.breakdown[index];
                  final color = chartColors[index % chartColors.length];

                  return SurfaceCard(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                SoftIcon(
                                  icon: ExpenseCategories.iconForId(
                                    item.category,
                                  ),
                                  color: color,
                                  size: 40,
                                  radius: 12,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'category_${item.category}'.tr(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '₹${item.totalAmount.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Pill(
                                  label:
                                      '${item.percentage.toStringAsFixed(0)}%',
                                  color: color,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: (item.percentage / 100).clamp(0.0, 1.0),
                                minHeight: 6,
                                color: color,
                                backgroundColor: color.withValues(alpha: 0.12),
                              ),
                            ),
                          ],
                        ),
                      )
                      .animate()
                      .fadeIn(delay: (300 + index * 60).ms)
                      .slideX(begin: -0.05, end: 0);
                }),
              ],
            ),
          );
        },
      ),
    );
  }
}
