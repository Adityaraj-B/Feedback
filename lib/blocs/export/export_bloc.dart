import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/feedback_repository.dart';
import '../../services/biometric_service.dart';
import '../../services/csv_export_service.dart';
import '../../services/media_store_service.dart';

// ------------------------------------------------------------------ events

sealed class ExportEvent extends Equatable {
  const ExportEvent();
  @override
  List<Object?> get props => [];
}

/// Refreshes the number of stored entries.
class ExportOverviewRequested extends ExportEvent {
  const ExportOverviewRequested();
}

/// Biometric gate, then CSV export to Downloads/Feedback/Exports.
class ExportRequested extends ExportEvent {
  const ExportRequested();
}

class ExportOpenRequested extends ExportEvent {
  const ExportOpenRequested();
}

// ------------------------------------------------------------------- state

enum ExportStatus { idle, authenticating, exporting, success, failure }

class ExportState extends Equatable {
  const ExportState({
    this.entryCount = 0,
    this.status = ExportStatus.idle,
    this.message,
    this.lastExport,
  });

  final int entryCount;
  final ExportStatus status;
  final String? message;
  final ExportResult? lastExport;

  bool get isBusy => status == ExportStatus.authenticating || status == ExportStatus.exporting;

  ExportState copyWith({
    int? entryCount,
    ExportStatus? status,
    String? Function()? message,
    ExportResult? Function()? lastExport,
  }) =>
      ExportState(
        entryCount: entryCount ?? this.entryCount,
        status: status ?? this.status,
        message: message != null ? message() : this.message,
        lastExport: lastExport != null ? lastExport() : this.lastExport,
      );

  @override
  List<Object?> get props => [entryCount, status, message, lastExport?.file.uri];
}

// -------------------------------------------------------------------- bloc

class ExportBloc extends Bloc<ExportEvent, ExportState> {
  ExportBloc(this._repository, this._biometrics, this._exporter, this._mediaStore)
      : super(const ExportState()) {
    on<ExportOverviewRequested>(_onOverview);
    on<ExportRequested>(_onExport);
    on<ExportOpenRequested>(_onOpen);
  }

  final FeedbackRepository _repository;
  final BiometricService _biometrics;
  final CsvExportService _exporter;
  final MediaStoreService _mediaStore;

  Future<void> _onOverview(ExportOverviewRequested e, Emitter<ExportState> emit) async {
    emit(state.copyWith(entryCount: await _repository.count()));
  }

  Future<void> _onExport(ExportRequested e, Emitter<ExportState> emit) async {
    if (state.isBusy) return;
    final count = await _repository.count();
    if (count == 0) {
      emit(
        state.copyWith(
          entryCount: 0,
          status: ExportStatus.failure,
          message: () => 'Nothing to export yet. Collect some feedback first.',
        ),
      );
      return;
    }

    emit(state.copyWith(entryCount: count, status: ExportStatus.authenticating, message: () => null));
    final auth = await _biometrics.authenticate('Confirm it is you to export $count feedback entries');
    if (!auth.isSuccess) {
      emit(
        state.copyWith(
          status: auth.result == BiometricResult.cancelled ? ExportStatus.idle : ExportStatus.failure,
          message: () => auth.result == BiometricResult.cancelled ? null : auth.message,
        ),
      );
      return;
    }

    emit(state.copyWith(status: ExportStatus.exporting));
    try {
      final result = await _exporter.export(await _repository.all());
      emit(
        state.copyWith(
          status: ExportStatus.success,
          lastExport: () => result,
          message: () => 'Saved ${result.rowCount} entries to ${result.file.publicPath}',
        ),
      );
    } on StorageFailure catch (err) {
      emit(state.copyWith(status: ExportStatus.failure, message: () => err.message));
    } catch (err) {
      emit(state.copyWith(status: ExportStatus.failure, message: () => 'Export failed: $err'));
    }
  }

  Future<void> _onOpen(ExportOpenRequested e, Emitter<ExportState> emit) async {
    final last = state.lastExport;
    if (last == null) return;
    final opened = await _mediaStore.open(last.file.uri, 'text/csv');
    if (!opened) {
      emit(
        state.copyWith(
          message: () => 'No app found to open CSV files. Find it in ${last.file.publicPath}',
        ),
      );
    }
  }
}
