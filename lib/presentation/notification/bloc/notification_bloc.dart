import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:maori_health/core/config/app_strings.dart';
import 'package:maori_health/domain/notification/usecases/get_notification_by_id_usecase.dart';
import 'package:maori_health/domain/notification/usecases/get_notifications_usecase.dart';
import 'package:maori_health/domain/notification/usecases/mark_all_notifications_as_read_usecase.dart';

import 'package:maori_health/presentation/notification/bloc/bloc.dart';

class NotificationBloc extends Bloc<NotificationEvent, NotificationState> {
  final GetNotificationsUsecase _getNotificationsUsecase;
  final GetNotificationByIdUsecase _getNotificationByIdUsecase;
  final MarkAllNotificationsAsReadUsecase _markAllNotificationsAsReadUsecase;

  NotificationBloc({
    required GetNotificationsUsecase getNotificationsUsecase,
    required GetNotificationByIdUsecase getNotificationByIdUsecase,
    required MarkAllNotificationsAsReadUsecase markAllNotificationsAsReadUsecase,
  }) : _getNotificationsUsecase = getNotificationsUsecase,
       _getNotificationByIdUsecase = getNotificationByIdUsecase,
       _markAllNotificationsAsReadUsecase = markAllNotificationsAsReadUsecase,
       super(const NotificationLoadingState()) {
    on<NotificationsLoadEvent>(_onNotificationsLoadEvent);
    on<NotificationLoadMoreEvent>(_onNotificationLoadMoreEvent);
    on<NotificationReadEvent>(_onNotificationReadEvent);
    on<NotificationMarkAllAsReadEvent>(_onNotificationMarkAllAsReadEvent);
  }

  Future<void> _onNotificationsLoadEvent(NotificationsLoadEvent event, Emitter<NotificationState> emit) async {
    emit(const NotificationLoadingState());

    final result = await _getNotificationsUsecase(page: 1);
    await result.fold(
      onFailure: (error) async {
        emit(NotificationErrorState(error.errorMessage ?? AppStrings.somethingWentWrong));
      },
      onSuccess: (response) async {
        emit(
          NotificationLoadedState(
            notifications: response.notifications,
            unreadCount: response.unreadCount,
            currentPage: response.currentPage,
            lastPage: response.lastPage,
          ),
        );
      },
    );
  }

  Future<void> _onNotificationLoadMoreEvent(NotificationLoadMoreEvent event, Emitter<NotificationState> emit) async {
    final currentState = state;
    if (currentState is! NotificationLoadedState || !currentState.hasMore || currentState.isLoadingMore) return;

    emit(currentState.copyWith(isLoadingMore: true));

    final nextPage = currentState.currentPage + 1;
    final result = await _getNotificationsUsecase(page: nextPage);

    await result.fold(
      onFailure: (error) async {
        emit(currentState.copyWith(isLoadingMore: false));
      },
      onSuccess: (response) async {
        emit(
          NotificationLoadedState(
            notifications: [...currentState.notifications, ...response.notifications],
            currentPage: response.currentPage,
            lastPage: response.lastPage,
            unreadCount: response.unreadCount,
          ),
        );
      },
    );
  }

  Future<void> _onNotificationReadEvent(NotificationReadEvent event, Emitter<NotificationState> emit) async {
    final currentState = state;
    if (currentState is! NotificationLoadedState) return;

    final result = await _getNotificationByIdUsecase(event.notificationId);
    await result.fold(
      onFailure: (error) async {},
      onSuccess: (updatedNotification) async {
        final updated = currentState.notifications.map((notification) {
          return notification.id == event.notificationId ? updatedNotification : notification;
        }).toList();
        emit(currentState.copyWith(notifications: updated, unreadCount: currentState.unreadCount - 1));
      },
    );
  }

  Future<void> _onNotificationMarkAllAsReadEvent(
    NotificationMarkAllAsReadEvent event,
    Emitter<NotificationState> emit,
  ) async {
    final currentState = state;
    if (currentState is! NotificationLoadedState || currentState.isMarkingAllAsRead) return;

    emit(currentState.copyWith(isMarkingAllAsRead: true));

    final result = await _markAllNotificationsAsReadUsecase();
    await result.fold(
      onFailure: (error) async {
        emit(
          NotificationMarkAllAsReadResultState(
            message: error.errorMessage ?? AppStrings.somethingWentWrong,
            isError: true,
            notifications: currentState.notifications,
            unreadCount: currentState.unreadCount,
            currentPage: currentState.currentPage,
            lastPage: currentState.lastPage,
          ),
        );
        emit(currentState.copyWith(isMarkingAllAsRead: false));
      },
      onSuccess: (message) async {
        final readAt = DateTime.now().toUtc().toIso8601String();
        final updated = currentState.notifications.map((n) => n.markedAsRead(readAt)).toList();
        emit(
          NotificationMarkAllAsReadResultState(
            message: (message == null || message.isEmpty) ? AppStrings.allNotificationsMarkedAsRead : message,
            isError: false,
            notifications: updated,
            unreadCount: 0,
            currentPage: currentState.currentPage,
            lastPage: currentState.lastPage,
          ),
        );
        emit(currentState.copyWith(notifications: updated, unreadCount: 0, isMarkingAllAsRead: false));
      },
    );
  }
}
