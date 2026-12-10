import 'package:maori_health/core/error/failures.dart';
import 'package:maori_health/core/result/result.dart';
import 'package:maori_health/domain/notification/repositories/notification_repository.dart';

class MarkAllNotificationsAsReadUsecase {
  final NotificationRepository _repository;

  MarkAllNotificationsAsReadUsecase({required NotificationRepository repository}) : _repository = repository;

  Future<Result<AppError, String?>> call() {
    return _repository.markAllAsRead();
  }
}
