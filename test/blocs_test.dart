import 'package:bloc_test/bloc_test.dart';
import 'package:feedback/blocs/auth/auth_bloc.dart';
import 'package:feedback/blocs/export/export_bloc.dart';
import 'package:feedback/blocs/feedback_form/feedback_form_bloc.dart';
import 'package:feedback/data/models/models.dart';
import 'package:feedback/data/repositories/feedback_repository.dart';
import 'package:feedback/data/repositories/owner_repository.dart';
import 'package:feedback/services/auth_service.dart';
import 'package:feedback/services/biometric_service.dart';
import 'package:feedback/services/csv_export_service.dart';
import 'package:feedback/services/media_picker_service.dart';
import 'package:feedback/services/media_store_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements AuthService {}

class _MockOwners extends Mock implements OwnerRepository {}

class _MockPicker extends Mock implements MediaPickerService {}

class _MockFeedbackRepo extends Mock implements FeedbackRepository {}

class _MockBiometric extends Mock implements BiometricService {}

class _MockExporter extends Mock implements CsvExportService {}

class _MockMediaStore extends Mock implements MediaStoreService {}

const _user = AppUser(uid: 'u2', email: 'other@gmail.com', displayName: 'Other');
final _owner = DeviceOwner(
  uid: 'u1',
  email: 'owner@gmail.com',
  displayName: 'Owner',
  registeredAt: DateTime(2026, 12, 1),
);

void main() {
  setUpAll(() {
    registerFallbackValue(_user);
    registerFallbackValue(_owner);
    registerFallbackValue(
      const FeedbackDraft(
        reporter: Reporter(name: '', email: '', phone: ''),
        title: '',
        category: BugCategory.other,
        severity: BugSeverity.low,
        description: '',
        media: [],
      ),
    );
    registerFallbackValue(<FeedbackEntry>[]);
  });

  group('AuthBloc', () {
    late _MockAuth auth;
    late _MockOwners owners;

    setUp(() {
      auth = _MockAuth();
      owners = _MockOwners();
      when(() => auth.isAvailable).thenReturn(true);
      when(() => auth.signOut()).thenAnswer((_) async {});
      when(() => owners.currentOwner()).thenAnswer((_) async => _owner);
    });

    blocTest<AuthBloc, AuthState>(
      'rejects and signs out an account that is not the device owner',
      build: () {
        when(() => auth.signInWithGoogle()).thenAnswer((_) async => _user);
        when(() => owners.claimOrVerify(any())).thenAnswer((_) async => OwnershipDenied(_owner));
        return AuthBloc(auth, owners);
      },
      act: (b) => b.add(const AuthGoogleSignInRequested()),
      expect: () => [
        isA<AuthState>().having((s) => s.status, 'status', AuthStatus.signingIn),
        isA<AuthState>()
            .having((s) => s.status, 'status', AuthStatus.unauthenticated)
            .having((s) => s.message, 'message', contains('not the owner'))
            .having((s) => s.registeredOwnerHint, 'hint', 'ow•••@gmail.com'),
      ],
      verify: (_) => verify(() => auth.signOut()).called(1),
    );

    blocTest<AuthBloc, AuthState>(
      'authenticates the device owner',
      build: () {
        when(() => auth.signInWithGoogle()).thenAnswer(
          (_) async => const AppUser(uid: 'u1', email: 'owner@gmail.com', displayName: 'Owner'),
        );
        when(() => owners.claimOrVerify(any()))
            .thenAnswer((_) async => OwnershipGranted(_owner, newlyRegistered: true));
        return AuthBloc(auth, owners);
      },
      act: (b) => b.add(const AuthGoogleSignInRequested()),
      expect: () => [
        isA<AuthState>().having((s) => s.status, 'status', AuthStatus.signingIn),
        isA<AuthState>()
            .having((s) => s.isAuthenticated, 'auth', true)
            .having((s) => s.isWelcome, 'welcome', true),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'explains when Firebase is not configured',
      build: () {
        when(() => auth.isAvailable).thenReturn(false);
        return AuthBloc(auth, owners);
      },
      act: (b) => b.add(const AuthStarted()),
      expect: () => [
        isA<AuthState>()
            .having((s) => s.firebaseAvailable, 'available', false)
            .having((s) => s.message, 'message', AuthBloc.notConfiguredMessage),
      ],
    );
  });

  group('FeedbackFormBloc', () {
    late _MockPicker picker;
    late _MockFeedbackRepo repo;

    setUp(() {
      picker = _MockPicker();
      repo = _MockFeedbackRepo();
    });

    blocTest<FeedbackFormBloc, FeedbackFormState>(
      'shows errors instead of advancing when details are invalid',
      build: () => FeedbackFormBloc(picker, repo),
      act: (b) => b
        ..add(const ReporterNameChanged('J'))
        ..add(const UserDetailsSubmitted()),
      skip: 1,
      expect: () => [
        isA<FeedbackFormState>()
            .having((s) => s.nameError, 'nameError', isNotNull)
            .having((s) => s.advanceTick, 'tick', 0),
      ],
    );

    blocTest<FeedbackFormBloc, FeedbackFormState>(
      'advances from user details when valid',
      build: () => FeedbackFormBloc(picker, repo),
      act: (b) => b
        ..add(const ReporterNameChanged('Jane Doe'))
        ..add(const ReporterEmailChanged('jane@x.com'))
        ..add(const ReporterPhoneChanged('9876543210'))
        ..add(const UserDetailsSubmitted()),
      skip: 3,
      expect: () => [
        isA<FeedbackFormState>()
            .having((s) => s.advancedFrom, 'from', FormStep.userDetails)
            .having((s) => s.advanceTick, 'tick', 1),
      ],
    );

    blocTest<FeedbackFormBloc, FeedbackFormState>(
      'caps attachments at maxMedia',
      build: () {
        when(() => picker.pick(MediaSource.gallery)).thenAnswer(
          (_) async => [
            for (var i = 0; i < 12; i++)
              PickedMedia(
                localPath: '/c/$i.jpg',
                fileName: '$i.jpg',
                mimeType: 'image/jpeg',
                kind: MediaKind.image,
                sizeBytes: 100,
              ),
          ],
        );
        return FeedbackFormBloc(picker, repo);
      },
      act: (b) => b.add(const MediaPickRequested(MediaSource.gallery)),
      expect: () => [
        isA<FeedbackFormState>().having((s) => s.isPicking, 'picking', true),
        isA<FeedbackFormState>()
            .having((s) => s.media.length, 'count', FeedbackFormState.maxMedia)
            .having((s) => s.mediaMessage, 'message', contains('2 skipped')),
      ],
    );

    blocTest<FeedbackFormBloc, FeedbackFormState>(
      'submits, then reset clears the form but keeps the session count',
      build: () {
        when(() => repo.submit(any(), any())).thenAnswer((_) async => 'id');
        return FeedbackFormBloc(picker, repo);
      },
      seed: () => const FeedbackFormState(
        name: 'Jane Doe',
        email: 'jane@x.com',
        phone: '9876543210',
        title: 'Crash on pay',
        description: 'The app crashes every time I tap pay.',
      ),
      act: (b) => b
        ..add(FeedbackSubmitted(_owner))
        ..add(const FeedbackFormReset()),
      expect: () => [
        isA<FeedbackFormState>().having((s) => s.submitStatus, 'status', SubmitStatus.submitting),
        isA<FeedbackFormState>()
            .having((s) => s.submitStatus, 'status', SubmitStatus.success)
            .having((s) => s.submittedCount, 'count', 1),
        const FeedbackFormState(submittedCount: 1),
      ],
    );
  });

  group('ExportBloc', () {
    late _MockFeedbackRepo repo;
    late _MockBiometric bio;
    late _MockExporter exporter;
    late _MockMediaStore store;

    setUp(() {
      repo = _MockFeedbackRepo();
      bio = _MockBiometric();
      exporter = _MockExporter();
      store = _MockMediaStore();
      when(() => repo.count()).thenAnswer((_) async => 3);
      when(() => repo.all()).thenAnswer((_) async => []);
    });

    blocTest<ExportBloc, ExportState>(
      'does not export when biometric authentication fails',
      build: () {
        when(() => bio.authenticate(any()))
            .thenAnswer((_) async => const BiometricOutcome(BiometricResult.failed, 'nope'));
        return ExportBloc(repo, bio, exporter, store);
      },
      act: (b) => b.add(const ExportRequested()),
      expect: () => [
        isA<ExportState>().having((s) => s.status, 'status', ExportStatus.authenticating),
        isA<ExportState>().having((s) => s.status, 'status', ExportStatus.failure),
      ],
      verify: (_) => verifyNever(() => exporter.export(any())),
    );

    blocTest<ExportBloc, ExportState>(
      'exports after successful authentication',
      build: () {
        when(() => bio.authenticate(any()))
            .thenAnswer((_) async => const BiometricOutcome(BiometricResult.success));
        when(() => exporter.export(any())).thenAnswer(
          (_) async => const ExportResult(
            file: SavedFile(uri: 'content://x/1', publicPath: 'Download/Feedback/Exports/f.csv'),
            rowCount: 3,
          ),
        );
        return ExportBloc(repo, bio, exporter, store);
      },
      act: (b) => b.add(const ExportRequested()),
      expect: () => [
        isA<ExportState>().having((s) => s.status, 'status', ExportStatus.authenticating),
        isA<ExportState>().having((s) => s.status, 'status', ExportStatus.exporting),
        isA<ExportState>()
            .having((s) => s.status, 'status', ExportStatus.success)
            .having((s) => s.lastExport?.file.publicPath, 'path', 'Download/Feedback/Exports/f.csv'),
      ],
    );

    blocTest<ExportBloc, ExportState>(
      'refuses to export an empty database without prompting',
      build: () {
        when(() => repo.count()).thenAnswer((_) async => 0);
        return ExportBloc(repo, bio, exporter, store);
      },
      act: (b) => b.add(const ExportRequested()),
      expect: () => [isA<ExportState>().having((s) => s.status, 'status', ExportStatus.failure)],
      verify: (_) => verifyNever(() => bio.authenticate(any())),
    );
  });
}
