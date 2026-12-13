import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:maori_health/core/config/app_strings.dart';
import 'package:maori_health/core/router/route_names.dart';
import 'package:maori_health/core/utils/extensions.dart';

import 'package:maori_health/presentation/notification/bloc/bloc.dart';
import 'package:maori_health/presentation/notification/widgets/notification_shimmer.dart';
import 'package:maori_health/presentation/notification/widgets/notification_tile.dart';
import 'package:maori_health/presentation/shared/widgets/confirmation_dialog.dart';
import 'package:maori_health/presentation/shared/widgets/error_view_widget.dart';
import 'package:maori_health/presentation/shared/widgets/no_data_found_widget.dart';
import 'package:maori_health/presentation/shared/widgets/pagination_wrapper.dart';
import 'package:maori_health/presentation/shared/widgets/swipe_refresh_wrapper.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key, this.onOpenSchedule});

  /// Called when a notification without a job schedule is tapped, to show the Schedule tab.
  final VoidCallback? onOpenSchedule;

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  @override
  void initState() {
    super.initState();
    context.read<NotificationBloc>().add(const NotificationsLoadEvent());
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<NotificationBloc, NotificationState>(
      listenWhen: (prev, curr) => curr is NotificationErrorState || curr is NotificationMarkAllAsReadResultState,
      listener: (context, state) {
        if (state is NotificationErrorState) {
          context.showSnackBar(state.errorMessage);
        } else if (state is NotificationMarkAllAsReadResultState) {
          context.showSnackBar(state.message, isError: state.isError);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const .fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.notification,
                        style: context.textTheme.headlineMedium?.copyWith(fontWeight: .bold),
                      ),
                    ),
                    const _MarkAllAsReadButton(),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: BlocBuilder<NotificationBloc, NotificationState>(
                    builder: (context, state) {
                      return switch (state) {
                        NotificationLoadingState() => const NotificationShimmer(),
                        NotificationErrorState(:final errorMessage) => ErrorViewWidget(
                          message: errorMessage,
                          onRetry: () => context.read<NotificationBloc>().add(const NotificationsLoadEvent()),
                        ),
                        NotificationLoadedState() => _buildContent(context, state),
                        _ => const SizedBox.shrink(),
                      };
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onRefresh(BuildContext context) async {
    context.read<NotificationBloc>().add(const NotificationsLoadEvent());
  }

  Widget _buildContent(BuildContext context, NotificationLoadedState state) {
    if (state.notifications.isEmpty) {
      return SwipeRefreshWrapper(
        onRefresh: () => _onRefresh(context),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [SliverFillRemaining(child: NoDataFoundWidget(message: AppStrings.noDataFound))],
        ),
      );
    }

    return PaginationWrapper(
      hasMore: state.hasMore,
      isLoadingMore: state.isLoadingMore,
      onLoadMore: () => context.read<NotificationBloc>().add(const NotificationLoadMoreEvent()),
      child: SwipeRefreshWrapper(
        onRefresh: () => _onRefresh(context),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const .symmetric(vertical: 8),
          itemCount: state.notifications.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, index) {
            final item = state.notifications[index];
            return NotificationTile(
              notification: item,
              onTap: () {
                if (!item.isRead) {
                  context.read<NotificationBloc>().add(NotificationReadEvent(item.id));
                }
                final scheduleId = item.data.jobScheduleId;
                if (scheduleId != null && scheduleId != 0) {
                  context.pushNamed(
                    RouteNames.scheduleDetails,
                    extra: {'fromScreenName': 'notification', 'scheduleId': scheduleId},
                  );
                } else {
                  widget.onOpenSchedule?.call();
                }
              },
            );
          },
        ),
      ),
    );
  }
}

class _MarkAllAsReadButton extends StatelessWidget {
  const _MarkAllAsReadButton();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationBloc, NotificationState>(
      buildWhen: (prev, curr) => curr is! NotificationMarkAllAsReadResultState,
      builder: (context, state) {
        if (state is! NotificationLoadedState || state.unreadCount <= 0) return const SizedBox.shrink();

        if (state.isMarkingAllAsRead) {
          return const Padding(
            padding: .symmetric(horizontal: 12),
            child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }

        return TextButton.icon(
          onPressed: () => _onMarkAllAsRead(context),
          icon: const Icon(Icons.done_all, size: 18),
          label: Text(AppStrings.markAllAsRead),
        );
      },
    );
  }

  Future<void> _onMarkAllAsRead(BuildContext context) async {
    final confirmed = await showConfirmationDialog(
      context,
      title: AppStrings.markAllAsRead,
      message: AppStrings.areYouSureYouWantToMarkAllAsRead,
      confirmText: AppStrings.yes,
      cancelText: AppStrings.no,
    );
    if (confirmed && context.mounted) {
      context.read<NotificationBloc>().add(const NotificationMarkAllAsReadEvent());
    }
  }
}
