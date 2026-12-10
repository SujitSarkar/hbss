import 'package:equatable/equatable.dart';

import 'package:maori_health/domain/notification/entities/notification_response.dart';

abstract class NotificationState extends Equatable {
  const NotificationState();

  @override
  List<Object?> get props => [];
}

class NotificationLoadingState extends NotificationState {
  const NotificationLoadingState();
}

class NotificationLoadedState extends NotificationState {
  final List<NotificationResponse> notifications;
  final int unreadCount;
  final int currentPage;
  final int lastPage;
  final bool isLoadingMore;
  final bool isMarkingAllAsRead;

  const NotificationLoadedState({
    required this.notifications,
    required this.unreadCount,
    required this.currentPage,
    required this.lastPage,
    this.isLoadingMore = false,
    this.isMarkingAllAsRead = false,
  });

  bool get hasMore => currentPage < lastPage;

  NotificationLoadedState copyWith({
    List<NotificationResponse>? notifications,
    int? unreadCount,
    int? currentPage,
    int? lastPage,
    bool? isLoadingMore,
    bool? isMarkingAllAsRead,
  }) {
    return NotificationLoadedState(
      notifications: notifications ?? this.notifications,
      unreadCount: unreadCount ?? this.unreadCount,
      currentPage: currentPage ?? this.currentPage,
      lastPage: lastPage ?? this.lastPage,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isMarkingAllAsRead: isMarkingAllAsRead ?? this.isMarkingAllAsRead,
    );
  }

  @override
  List<Object?> get props => [notifications, unreadCount, currentPage, lastPage, isLoadingMore, isMarkingAllAsRead];
}

class NotificationErrorState extends NotificationState {
  final String errorMessage;

  const NotificationErrorState(this.errorMessage);

  @override
  List<Object?> get props => [errorMessage];
}

/// One-off result of "mark all as read"; the bloc re-emits the [NotificationLoadedState] right after.
class NotificationMarkAllAsReadResultState extends NotificationLoadedState {
  final String message;
  final bool isError;

  const NotificationMarkAllAsReadResultState({
    required this.message,
    required this.isError,
    required super.notifications,
    required super.unreadCount,
    required super.currentPage,
    required super.lastPage,
  });

  @override
  List<Object?> get props => [...super.props, message, isError];
}
