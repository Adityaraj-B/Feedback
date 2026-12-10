import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/utils/validators.dart';
import '../../data/models/models.dart';
import '../../data/repositories/feedback_repository.dart';
import '../../services/media_picker_service.dart';
import '../../services/media_store_service.dart';

// ------------------------------------------------------------------ events

sealed class FeedbackFormEvent extends Equatable {
  const FeedbackFormEvent();
  @override
  List<Object?> get props => [];
}

class ReporterNameChanged extends FeedbackFormEvent {
  const ReporterNameChanged(this.value);
  final String value;
  @override
  List<Object?> get props => [value];
}

class ReporterEmailChanged extends FeedbackFormEvent {
  const ReporterEmailChanged(this.value);
  final String value;
  @override
  List<Object?> get props => [value];
}

class ReporterPhoneChanged extends FeedbackFormEvent {
  const ReporterPhoneChanged(this.value);
  final String value;
  @override
  List<Object?> get props => [value];
}

/// "Continue" on the User Details screen.
class UserDetailsSubmitted extends FeedbackFormEvent {
  const UserDetailsSubmitted();
}

class BugTitleChanged extends FeedbackFormEvent {
  const BugTitleChanged(this.value);
  final String value;
  @override
  List<Object?> get props => [value];
}

class BugCategoryChanged extends FeedbackFormEvent {
  const BugCategoryChanged(this.value);
  final BugCategory value;
  @override
  List<Object?> get props => [value];
}

class BugSeverityChanged extends FeedbackFormEvent {
  const BugSeverityChanged(this.value);
  final BugSeverity value;
  @override
  List<Object?> get props => [value];
}

class BugDescriptionChanged extends FeedbackFormEvent {
  const BugDescriptionChanged(this.value);
  final String value;
  @override
  List<Object?> get props => [value];
}

/// "Continue" on the Bug Description screen.
class BugDetailsSubmitted extends FeedbackFormEvent {
  const BugDetailsSubmitted();
}

class MediaPickRequested extends FeedbackFormEvent {
  const MediaPickRequested(this.source);
  final MediaSource source;
  @override
  List<Object?> get props => [source];
}

class MediaRemoved extends FeedbackFormEvent {
  const MediaRemoved(this.index);
  final int index;
  @override
  List<Object?> get props => [index];
}

class FeedbackSubmitted extends FeedbackFormEvent {
  const FeedbackSubmitted(this.owner);
  final DeviceOwner owner;
  @override
  List<Object?> get props => [owner];
}

/// Clears the form so the next person can submit.
class FeedbackFormReset extends FeedbackFormEvent {
  const FeedbackFormReset();
}

// ------------------------------------------------------------------- state

enum FormStep { userDetails, bugDescription, media }

enum SubmitStatus { idle, submitting, success, failure }

class FeedbackFormState extends Equatable {
  const FeedbackFormState({
    this.name = '',
    this.email = '',
    this.phone = '',
    this.title = '',
    this.category = BugCategory.functionality,
    this.severity = BugSeverity.medium,
    this.description = '',
    this.media = const [],
    this.showDetailsErrors = false,
    this.showBugErrors = false,
    this.advancedFrom,
    this.advanceTick = 0,
    this.isPicking = false,
    this.mediaMessage,
    this.submitStatus = SubmitStatus.idle,
    this.submitError,
    this.submittedCount = 0,
  });

  static const maxMedia = 10;
  static const maxFileBytes = 100 * 1024 * 1024;

  final String name;
  final String email;
  final String phone;
  final String title;
  final BugCategory category;
  final BugSeverity severity;
  final String description;
  final List<PickedMedia> media;

  /// Errors are only revealed after the user tries to continue.
  final bool showDetailsErrors;
  final bool showBugErrors;

  /// One-shot navigation signal: the step that just validated, and a tick
  /// that changes every time so listeners fire once per press.
  final FormStep? advancedFrom;
  final int advanceTick;

  final bool isPicking;
  final String? mediaMessage;
  final SubmitStatus submitStatus;
  final String? submitError;

  /// Entries submitted in this session (drives the counter on screen 2).
  final int submittedCount;

  String? get nameError => showDetailsErrors ? Validators.name(name) : null;
  String? get emailError => showDetailsErrors ? Validators.email(email) : null;
  String? get phoneError => showDetailsErrors ? Validators.phone(phone) : null;
  String? get titleError => showBugErrors ? Validators.title(title) : null;
  String? get descriptionError => showBugErrors ? Validators.description(description) : null;

  bool get detailsValid =>
      Validators.name(name) == null &&
      Validators.email(email) == null &&
      Validators.phone(phone) == null;

  bool get bugValid => Validators.title(title) == null && Validators.description(description) == null;

  /// 0..1 progress used by the step header.
  double get detailsProgress =>
      [Validators.name(name), Validators.email(email), Validators.phone(phone)]
          .where((e) => e == null)
          .length /
      3;

  bool get isSubmitting => submitStatus == SubmitStatus.submitting;

  FeedbackFormState copyWith({
    String? name,
    String? email,
    String? phone,
    String? title,
    BugCategory? category,
    BugSeverity? severity,
    String? description,
    List<PickedMedia>? media,
    bool? showDetailsErrors,
    bool? showBugErrors,
    FormStep? advancedFrom,
    int? advanceTick,
    bool? isPicking,
    String? Function()? mediaMessage,
    SubmitStatus? submitStatus,
    String? Function()? submitError,
    int? submittedCount,
  }) =>
      FeedbackFormState(
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        title: title ?? this.title,
        category: category ?? this.category,
        severity: severity ?? this.severity,
        description: description ?? this.description,
        media: media ?? this.media,
        showDetailsErrors: showDetailsErrors ?? this.showDetailsErrors,
        showBugErrors: showBugErrors ?? this.showBugErrors,
        advancedFrom: advancedFrom ?? this.advancedFrom,
        advanceTick: advanceTick ?? this.advanceTick,
        isPicking: isPicking ?? this.isPicking,
        mediaMessage: mediaMessage != null ? mediaMessage() : this.mediaMessage,
        submitStatus: submitStatus ?? this.submitStatus,
        submitError: submitError != null ? submitError() : this.submitError,
        submittedCount: submittedCount ?? this.submittedCount,
      );

  @override
  List<Object?> get props => [
        name,
        email,
        phone,
        title,
        category,
        severity,
        description,
        media,
        showDetailsErrors,
        showBugErrors,
        advancedFrom,
        advanceTick,
        isPicking,
        mediaMessage,
        submitStatus,
        submitError,
        submittedCount,
      ];
}

// -------------------------------------------------------------------- bloc

class FeedbackFormBloc extends Bloc<FeedbackFormEvent, FeedbackFormState> {
  FeedbackFormBloc(this._picker, this._repository) : super(const FeedbackFormState()) {
    on<ReporterNameChanged>((e, emit) => emit(state.copyWith(name: e.value)));
    on<ReporterEmailChanged>((e, emit) => emit(state.copyWith(email: e.value)));
    on<ReporterPhoneChanged>((e, emit) => emit(state.copyWith(phone: e.value)));
    on<UserDetailsSubmitted>(_onDetailsSubmitted);
    on<BugTitleChanged>((e, emit) => emit(state.copyWith(title: e.value)));
    on<BugCategoryChanged>((e, emit) => emit(state.copyWith(category: e.value)));
    on<BugSeverityChanged>((e, emit) => emit(state.copyWith(severity: e.value)));
    on<BugDescriptionChanged>((e, emit) => emit(state.copyWith(description: e.value)));
    on<BugDetailsSubmitted>(_onBugSubmitted);
    on<MediaPickRequested>(_onPick);
    on<MediaRemoved>(_onRemove);
    on<FeedbackSubmitted>(_onSubmit);
    on<FeedbackFormReset>(
      (e, emit) => emit(FeedbackFormState(submittedCount: state.submittedCount)),
    );
  }

  final MediaPickerService _picker;
  final FeedbackRepository _repository;

  void _onDetailsSubmitted(UserDetailsSubmitted e, Emitter<FeedbackFormState> emit) {
    emit(
      state.detailsValid
          ? state.copyWith(
              showDetailsErrors: false,
              advancedFrom: FormStep.userDetails,
              advanceTick: state.advanceTick + 1,
            )
          : state.copyWith(showDetailsErrors: true),
    );
  }

  void _onBugSubmitted(BugDetailsSubmitted e, Emitter<FeedbackFormState> emit) {
    emit(
      state.bugValid
          ? state.copyWith(
              showBugErrors: false,
              advancedFrom: FormStep.bugDescription,
              advanceTick: state.advanceTick + 1,
            )
          : state.copyWith(showBugErrors: true),
    );
  }

  Future<void> _onPick(MediaPickRequested e, Emitter<FeedbackFormState> emit) async {
    if (state.isPicking) return;
    final remaining = FeedbackFormState.maxMedia - state.media.length;
    if (remaining <= 0) {
      emit(state.copyWith(mediaMessage: () => 'You can attach up to ${FeedbackFormState.maxMedia} files.'));
      return;
    }
    emit(state.copyWith(isPicking: true, mediaMessage: () => null));
    try {
      final picked = await _picker.pick(e.source);
      final known = state.media.map((m) => m.localPath).toSet();
      final tooBig = picked.where((m) => m.sizeBytes > FeedbackFormState.maxFileBytes).length;
      final fresh = picked
          .where((m) => m.sizeBytes <= FeedbackFormState.maxFileBytes && !known.contains(m.localPath))
          .toList();
      final accepted = fresh.take(remaining).toList();
      final dropped = fresh.length - accepted.length;

      String? message;
      if (tooBig > 0) {
        message = '$tooBig file(s) skipped: larger than 100 MB.';
      } else if (dropped > 0) {
        message = 'Only ${FeedbackFormState.maxMedia} files can be attached; $dropped skipped.';
      }
      emit(
        state.copyWith(
          isPicking: false,
          media: [...state.media, ...accepted],
          mediaMessage: () => message,
        ),
      );
    } catch (err) {
      emit(state.copyWith(isPicking: false, mediaMessage: () => 'Could not open picker: $err'));
    }
  }

  void _onRemove(MediaRemoved e, Emitter<FeedbackFormState> emit) {
    if (e.index < 0 || e.index >= state.media.length) return;
    emit(state.copyWith(media: [...state.media]..removeAt(e.index), mediaMessage: () => null));
  }

  Future<void> _onSubmit(FeedbackSubmitted e, Emitter<FeedbackFormState> emit) async {
    if (state.isSubmitting) return;
    if (!state.detailsValid || !state.bugValid) {
      emit(
        state.copyWith(
          submitStatus: SubmitStatus.failure,
          submitError: () => 'Some details are missing. Go back and complete the form.',
        ),
      );
      return;
    }
    emit(state.copyWith(submitStatus: SubmitStatus.submitting, submitError: () => null));
    try {
      await _repository.submit(
        FeedbackDraft(
          reporter: Reporter(
            name: state.name.trim(),
            email: state.email.trim(),
            phone: state.phone.trim(),
          ),
          title: state.title.trim(),
          category: state.category,
          severity: state.severity,
          description: state.description.trim(),
          media: state.media,
        ),
        e.owner,
      );
      emit(
        state.copyWith(
          submitStatus: SubmitStatus.success,
          submittedCount: state.submittedCount + 1,
        ),
      );
    } on StorageFailure catch (err) {
      emit(state.copyWith(submitStatus: SubmitStatus.failure, submitError: () => err.message));
    } catch (err) {
      emit(
        state.copyWith(
          submitStatus: SubmitStatus.failure,
          submitError: () => 'Could not save feedback: $err',
        ),
      );
    }
  }
}
