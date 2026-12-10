import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:maori_health/core/config/assets.dart';
import 'package:maori_health/core/config/app_strings.dart';
import 'package:maori_health/core/network/api_endpoints.dart';
import 'package:maori_health/core/router/route_names.dart';
import 'package:maori_health/core/utils/extensions.dart';

import 'package:maori_health/domain/dashboard/entities/dashboard_response.dart';
import 'package:maori_health/domain/schedule/entities/schedule.dart';
import 'package:maori_health/presentation/app_settings/bloc/app_settings_bloc.dart';

import 'package:maori_health/presentation/auth/bloc/bloc.dart';
import 'package:maori_health/presentation/dashboard/bloc/bloc.dart';
import 'package:maori_health/presentation/offline_sync/bloc/bloc.dart';
import 'package:maori_health/presentation/dashboard/widgets/dashboard_shimmer.dart';
import 'package:maori_health/presentation/dashboard/widgets/job_list_builder_widget.dart';
import 'package:maori_health/presentation/lookup_enums/bloc/bloc.dart';
import 'package:maori_health/presentation/dashboard/widgets/schedule_slider.dart';
import 'package:maori_health/presentation/dashboard/widgets/stat_card.dart';
import 'package:maori_health/presentation/shared/widgets/error_view_widget.dart';
import 'package:maori_health/presentation/shared/widgets/swipe_refresh_wrapper.dart';

class DashboardPage extends StatelessWidget {
  /// Called when the "Active Job" card is tapped (switches to the Schedule tab).
  final VoidCallback? onActiveJobTap;

  const DashboardPage({super.key, this.onActiveJobTap});

  @override
  Widget build(BuildContext context) {
    return _DashboardView(onActiveJobTap: onActiveJobTap);
  }
}

class _DashboardView extends StatefulWidget {
  final VoidCallback? onActiveJobTap;

  const _DashboardView({this.onActiveJobTap});

  @override
  State<_DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<_DashboardView> {
  final GlobalKey _availableJobsSectionKey = GlobalKey();

  void _scrollToAvailableJobs() {
    final sectionContext = _availableJobsSectionKey.currentContext;
    if (sectionContext == null) return;
    Scrollable.ensureVisible(
      sectionContext,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<OfflineSyncBloc, OfflineSyncState>(
      listenWhen: (prev, curr) => prev.status == OfflineSyncStatus.syncing && curr.status == OfflineSyncStatus.idle,
      listener: (context, state) {
        if (context.mounted) {
          _onRefresh(context);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: BlocBuilder<DashboardBloc, DashboardState>(
            builder: (context, state) => switch (state) {
              DashboardInitialState() || DashboardLoadingState() => const DashboardShimmer(),
              DashboardErrorState(:final message) => ErrorViewWidget(
                message: message,
                onRetry: () => _onRefresh(context),
              ),
              DashboardLoadedState(:final dashboardData) => _buildLoaded(context, dashboardData),
            },
          ),
        ),
      ),
    );
  }

  Future<void> _onRefresh(BuildContext context) async {
    context.read<DashboardBloc>().add(const DashboardLoadEvent());

    // Load LookupEnums if not loaded
    if (context.read<LookupEnumsBloc>().state is! LookupEnumsLoadedState) {
      context.read<LookupEnumsBloc>().add(const LoadLookupEnumsEvent());
    }
  }

  void _onScheduleTap(BuildContext context, Schedule schedule) async {
    final shouldRefresh = await context.pushNamed<bool>(
      RouteNames.scheduleDetails,
      extra: {'fromScreenName': RouteNames.dashboard, 'schedule': schedule},
    );
    if (shouldRefresh == true && context.mounted) {
      _onRefresh(context);
    }
  }

  Widget _buildLoaded(BuildContext context, DashboardResponse dashboardData) {
    final statsItems = _buildStatsItems(dashboardData);

    return SwipeRefreshWrapper(
      onRefresh: () => _onRefresh(context),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const .fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: .start,
          children: [
            _buildHeader(context),
            const SizedBox(height: 20),

            // Stats Grid
            GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.3,
              ),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: statsItems.length,
              itemBuilder: (context, index) => StatCard(
                value: statsItems[index].value,
                label: statsItems[index].label,
                onTap: statsItems[index].onTap,
              ),
            ),
            const SizedBox(height: 24),

            // Current Scheduled Job
            if (dashboardData.currentSchedule != null) ...[
              JobListBuilderWidget(
                title: AppStrings.currentScheduled,
                jobs: [dashboardData.currentSchedule!],
                onJobTap: (job) => _onScheduleTap(context, job),
              ),
              const SizedBox(height: 16),
            ],

            // Next Scheduled Job
            if (dashboardData.nextSchedule != null) ...[
              JobListBuilderWidget(
                title: AppStrings.nextSchedule,
                jobs: [dashboardData.nextSchedule!],
                onJobTap: (job) => _onScheduleTap(context, job),
              ),
              const SizedBox(height: 16),
            ],

            // Today Scheduled Jobs
            if (dashboardData.todaysSchedules.isNotEmpty) ...[
              JobListBuilderWidget(
                title: AppStrings.todaySchedule,
                jobs: dashboardData.todaysSchedules,
                onJobTap: (job) => _onScheduleTap(context, job),
              ),
              const SizedBox(height: 16),
            ],

            // Upcoming Scheduled Jobs
            if (dashboardData.upcomingSchedules.isNotEmpty) ...[
              JobListBuilderWidget(
                title: AppStrings.upcomingSchedule,
                jobs: dashboardData.upcomingSchedules,
                onJobTap: (job) => _onScheduleTap(context, job),
              ),
              const SizedBox(height: 16),
            ],

            // Available Jobs (kept last so the "Available Job" card can scroll down to it)
            Column(
              key: _availableJobsSectionKey,
              crossAxisAlignment: .start,
              children: [
                Text(AppStrings.availableJobs, style: context.textTheme.titleMedium?.copyWith(fontWeight: .bold)),
                const SizedBox(height: 12),
                if (dashboardData.availableJobs.isNotEmpty)
                  ScheduleSlider(
                    schedules: dashboardData.availableJobs,
                    onScheduleTap: (schedule) => _onScheduleTap(context, schedule),
                  )
                else
                  Text(
                    AppStrings.noAvailableJobs,
                    style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final textTheme = context.textTheme;

    return BlocBuilder<AppSettingsBloc, AppSettingsState>(
      builder: (context, state) {
        final appSettings = state is AppSettingsLoadedState ? state.appSettings : null;
        return BlocBuilder<AuthBloc, AuthState>(
          buildWhen: (prev, curr) => prev.user != curr.user,
          builder: (context, state) {
            final name = state.user?.firstName ?? '';
            return Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      Text(
                        '${AppStrings.hi}, $name',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.headlineSmall?.copyWith(fontWeight: .bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppStrings.welcomeTo} ${appSettings?.mobileAppName ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(color: context.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CachedNetworkImage(
                  imageUrl: ApiEndpoints.imageUrl(appSettings?.mobileLogo ?? ''),
                  height: 48,
                  placeholder: (_, _) => Image.asset(Assets.assetsImagesBannerLogo, height: 48),
                  errorWidget: (_, _, _) => Image.asset(Assets.assetsImagesBannerLogo, height: 48),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<StatsGridItem> _buildStatsItems(DashboardResponse dashboardData) {
    return [
      StatsGridItem(
        value: '${dashboardData.stats.activeJobs}',
        label: AppStrings.activeJob,
        onTap: widget.onActiveJobTap,
      ),
      StatsGridItem(
        value: '${dashboardData.availableJobs.length}',
        label: AppStrings.availableJob,
        onTap: _scrollToAvailableJobs,
      ),
    ];
  }
}

class StatsGridItem {
  final String value;
  final String label;
  final VoidCallback? onTap;

  const StatsGridItem({required this.value, required this.label, this.onTap});
}
