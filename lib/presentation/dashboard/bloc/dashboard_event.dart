import 'package:equatable/equatable.dart';

abstract class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object?> get props => [];
}

class DashboardLoadEvent extends DashboardEvent {
  const DashboardLoadEvent();
}

/// Drops any in-memory dashboard (e.g. on sign-out) so the next account starts clean.
class DashboardResetEvent extends DashboardEvent {
  const DashboardResetEvent();
}
