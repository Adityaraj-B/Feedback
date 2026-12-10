import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/models.dart';
import '../../data/repositories/feedback_repository.dart';
import '../../services/biometric_service.dart';
import '../../services/media_store_service.dart';

// ------------------------------------------------------------------ events

sealed class DashboardEvent extends Equatable {
  const DashboardEvent();
  @override
  List<Object?> get props => [];
}

/// The owner opened the dashboard: ask for biometrics, then load.
class DashboardOpened extends DashboardEvent {
  const DashboardOpened();
}

class DashboardRefreshed extends DashboardEvent {
  const DashboardRefreshed();
}

class DashboardQueryChanged extends DashboardEvent {
  const DashboardQueryChanged(this.query);
  final String query;
  @override
  List<Object?> get props => [query];
}

class DashboardSeverityFilterChanged extends DashboardEvent {
  const DashboardSeverityFilterChanged(this.severity);
  final BugSeverity? severity;
  @override
  List<Object?> get props => [severity];
}

class DashboardCategoryFilterChanged extends DashboardEvent {
  const DashboardCategoryFilterChanged(this.category);
  final BugCategory? category;
  @override
  List<Object?> get props => [category];
}

class DashboardMediaOpened extends DashboardEvent {
  const DashboardMediaOpened(this.media);
  final StoredMedia media;
  @override
  List<Object?> get props => [media];
}

class DashboardEntryDeleted extends DashboardEvent {
  const DashboardEntryDeleted(this.id);
  final String id;
  @override
  List<Object?> get props => [id];
}

// ------------------------------------------------------------------- state

enum DashboardStatus { locked, unlocking, loading, ready, failure }

class DashboardStats extends Equatable {
  const DashboardStats({
    this.total = 0,
    this.thisWeek = 0,
    this.urgent = 0,
    this.withMedia = 0,
    this.bySeverity = const {},
    this.byCategory = const {},
    this.daily = const [],
  });

  /// Number of days in [daily].
  static const trendDays = 14;

  factory DashboardStats.from(List<FeedbackEntry> entries, DateTime now) {
    final weekAgo = now.subtract(const Duration(days: 7));
    final bySeverity = {for (final s in BugSeverity.values) s: 0};
    final byCategory = {for (final c in BugCategory.values) c: 0};
    var thisWeek = 0, withMedia = 0;
    final today = DateTime(now.year, now.month, now.day);
    final daily = List<int>.filled(trendDays, 0);
    for (final e in entries) {
      final day = DateTime(e.createdAt.year, e.createdAt.month, e.createdAt.day);
      final back = today.difference(day).inDays;
      if (back >= 0 && back < trendDays) daily[trendDays - 1 - back]++;
      bySeverity[e.severity] = bySeverity[e.severity]! + 1;
      byCategory[e.category] = byCategory[e.category]! + 1;
      if (e.createdAt.isAfter(weekAgo)) thisWeek++;
      if (e.media.isNotEmpty) withMedia++;
    }
    return DashboardStats(
      total: entries.length,
      thisWeek: thisWeek,
      urgent: bySeverity[BugSeverity.high]! + bySeverity[BugSeverity.critical]!,
      withMedia: withMedia,
      bySeverity: bySeverity,
      byCategory: byCategory,
      daily: daily,
    );
  }

  final int total;
  final int thisWeek;

  /// High + critical.
  final int urgent;
  final int withMedia;
  final Map<BugSeverity, int> bySeverity;
  final Map<BugCategory, int> byCategory;

  /// Reports per day, oldest first; the last element is today.
  final List<int> daily;

  @override
  List<Object?> get props => [total, thisWeek, urgent, withMedia, bySeverity, byCategory, daily];
}

class DashboardState extends Equatable {
  const DashboardState({
    this.status = DashboardStatus.locked,
    this.entries = const [],
    this.stats = const DashboardStats(),
    this.query = '',
    this.severityFilter,
    this.categoryFilter,
    this.message,
    this.deletedId,
  });

  final DashboardStatus status;

  /// All entries, newest first.
  final List<FeedbackEntry> entries;
  final DashboardStats stats;
  final String query;
  final BugSeverity? severityFilter;
  final BugCategory? categoryFilter;
  final String? message;

  /// Set once after a delete so an open detail screen can close itself.
  final String? deletedId;

  bool get isUnlocked => status == DashboardStatus.ready || status == DashboardStatus.loading;

  bool get hasFilters => query.trim().isNotEmpty || severityFilter != null || categoryFilter != null;

  List<FeedbackEntry> get visible {
    final q = query.trim().toLowerCase();
    return entries.where((e) {
      if (severityFilter != null && e.severity != severityFilter) return false;
      if (categoryFilter != null && e.category != categoryFilter) return false;
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.description.toLowerCase().contains(q) ||
          e.reporter.name.toLowerCase().contains(q) ||
          e.reporter.email.toLowerCase().contains(q);
    }).toList();
  }

  FeedbackEntry? byId(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  DashboardState copyWith({
    DashboardStatus? status,
    List<FeedbackEntry>? entries,
    DashboardStats? stats,
    String? query,
    BugSeverity? Function()? severityFilter,
    BugCategory? Function()? categoryFilter,
    String? Function()? message,
    String? Function()? deletedId,
  }) =>
      DashboardState(
        status: status ?? this.status,
        entries: entries ?? this.entries,
        stats: stats ?? this.stats,
        query: query ?? this.query,
        severityFilter: severityFilter != null ? severityFilter() : this.severityFilter,
        categoryFilter: categoryFilter != null ? categoryFilter() : this.categoryFilter,
        message: message != null ? message() : this.message,
        deletedId: deletedId != null ? deletedId() : this.deletedId,
      );

  @override
  List<Object?> get props =>
      [status, entries, stats, query, severityFilter, categoryFilter, message, deletedId];
}

// -------------------------------------------------------------------- bloc

/// Owner-only overview of collected feedback. Viewing reporters' personal
/// data is gated by the same biometric check as the CSV export.
class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  DashboardBloc(this._repository, this._biometrics, this._mediaStore, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(const DashboardState()) {
    on<DashboardOpened>(_onOpened);
    on<DashboardRefreshed>((e, emit) => _load(emit));
    on<DashboardQueryChanged>((e, emit) => emit(state.copyWith(query: e.query)));
    on<DashboardSeverityFilterChanged>(
      (e, emit) => emit(state.copyWith(severityFilter: () => e.severity)),
    );
    on<DashboardCategoryFilterChanged>(
      (e, emit) => emit(state.copyWith(categoryFilter: () => e.category)),
    );
    on<DashboardEntryDeleted>(_onDeleted);
    on<DashboardMediaOpened>(_onMediaOpened);
  }

  final FeedbackRepository _repository;
  final BiometricService _biometrics;
  final MediaStoreService _mediaStore;
  final DateTime Function() _clock;

  /// Preview bytes for an attachment tile (cached by the service).
  Future<Uint8List?> thumbnailFor(StoredMedia m) => _mediaStore.thumbnail(m.uri, m.mimeType);

  Future<void> _onMediaOpened(DashboardMediaOpened e, Emitter<DashboardState> emit) async {
    final ok = await _mediaStore.open(e.media.uri, e.media.mimeType);
    if (!ok) {
      emit(state.copyWith(message: () => 'Could not open ${e.media.fileName}. It may have been deleted.'));
    }
  }

  Future<void> _onOpened(DashboardOpened e, Emitter<DashboardState> emit) async {
    if (state.status == DashboardStatus.unlocking) return;
    emit(state.copyWith(status: DashboardStatus.unlocking, message: () => null));
    final auth = await _biometrics.authenticate('Unlock the feedback dashboard');
    if (!auth.isSuccess) {
      emit(
        state.copyWith(
          status: DashboardStatus.locked,
          message: () => auth.result == BiometricResult.cancelled ? null : auth.message,
        ),
      );
      return;
    }
    await _load(emit);
  }

  Future<void> _load(Emitter<DashboardState> emit) async {
    emit(state.copyWith(status: DashboardStatus.loading, message: () => null));
    try {
      final entries = (await _repository.all()).reversed.toList();
      emit(
        state.copyWith(
          status: DashboardStatus.ready,
          entries: entries,
          stats: DashboardStats.from(entries, _clock()),
        ),
      );
    } catch (err) {
      emit(state.copyWith(status: DashboardStatus.failure, message: () => 'Could not load feedback: $err'));
    }
  }

  Future<void> _onDeleted(DashboardEntryDeleted e, Emitter<DashboardState> emit) async {
    try {
      final failed = await _repository.delete(e.id);
      final entries = state.entries.where((x) => x.id != e.id).toList();
      emit(
        state.copyWith(
          entries: entries,
          stats: DashboardStats.from(entries, _clock()),
          deletedId: () => e.id,
          message: () => failed == 0
              ? 'Entry deleted'
              : 'Entry deleted. $failed file(s) could not be removed from Downloads.',
        ),
      );
    } catch (err) {
      emit(state.copyWith(message: () => 'Could not delete: $err'));
    }
  }
}
