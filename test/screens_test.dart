import 'package:feedback/blocs/auth/auth_bloc.dart';
import 'package:feedback/blocs/export/export_bloc.dart';
import 'package:feedback/blocs/feedback_form/feedback_form_bloc.dart';
import 'package:feedback/core/theme/app_theme.dart';
import 'package:feedback/data/models/models.dart';
import 'package:feedback/data/repositories/feedback_repository.dart';
import 'package:feedback/data/repositories/owner_repository.dart';
import 'package:feedback/services/auth_service.dart';
import 'package:feedback/services/biometric_service.dart';
import 'package:feedback/services/csv_export_service.dart';
import 'package:feedback/services/media_picker_service.dart';
import 'package:feedback/services/media_store_service.dart';
import 'package:feedback/ui/screens/bug_description_screen.dart';
import 'package:feedback/ui/screens/login_screen.dart';
import 'package:feedback/ui/screens/media_collection_screen.dart';
import 'package:feedback/ui/screens/thank_you_screen.dart';
import 'package:feedback/ui/screens/user_details_screen.dart';
import 'package:feedback/ui/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements AuthService {}

class _MockOwners extends Mock implements OwnerRepository {}

class _MockPicker extends Mock implements MediaPickerService {}

class _MockFeedbackRepo extends Mock implements FeedbackRepository {}

class _MockBiometric extends Mock implements BiometricService {}

class _MockExporter extends Mock implements CsvExportService {}

class _MockMediaStore extends Mock implements MediaStoreService {}

final _owner = DeviceOwner(
  uid: 'u1',
  email: 'owner@gmail.com',
  displayName: 'Owner Person',
  registeredAt: DateTime(2026, 12, 1),
);

void main() {
  setUpAll(() {
    registerFallbackValue(_owner);
    registerFallbackValue(const AppUser(uid: '', email: '', displayName: ''));
    registerFallbackValue(<FeedbackEntry>[]);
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
  });

  late _MockAuth auth;
  late _MockOwners owners;
  late _MockFeedbackRepo repo;

  setUp(() {
    auth = _MockAuth();
    owners = _MockOwners();
    repo = _MockFeedbackRepo();
    when(() => auth.isAvailable).thenReturn(true);
    when(() => auth.currentUser).thenReturn(
      const AppUser(uid: 'u1', email: 'owner@gmail.com', displayName: 'Owner Person'),
    );
    when(() => owners.claimOrVerify(any()))
        .thenAnswer((_) async => OwnershipGranted(_owner, newlyRegistered: false));
    when(() => owners.currentOwner()).thenAnswer((_) async => _owner);
    when(() => repo.count()).thenAnswer((_) async => 4);
    when(() => repo.submit(any(), any())).thenAnswer((_) async => 'id');
  });

  Widget harness(Widget home, {AuthBloc? authBloc}) => MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => authBloc ?? (AuthBloc(auth, owners)..add(const AuthStarted()))),
          BlocProvider(create: (_) => FeedbackFormBloc(_MockPicker(), repo)),
          BlocProvider(
            create: (_) => ExportBloc(repo, _MockBiometric(), _MockExporter(), _MockMediaStore())
              ..add(const ExportOverviewRequested()),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: home),
      );

  testWidgets('login screen renders and explains missing Firebase', (tester) async {
    when(() => auth.isAvailable).thenReturn(false);
    await tester.binding.setSurfaceSize(const Size(400, 860));
    await tester.pumpWidget(harness(const LoginScreen()));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.textContaining('Firebase is not configured'), findsOneWidget);
    expect(find.textContaining('Registered to ow•••@gmail.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _unmount(tester);
  });

  testWidgets('full form flow reaches Thank You and returns to User Details', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    await tester.pumpWidget(harness(const UserDetailsScreen()));
    await _frames(tester);
    expect(find.text('Who is reporting?'), findsOneWidget);
    expect(find.text('4 collected'), findsOneWidget);

    // Invalid -> errors shown, no navigation.
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Please enter a name'), findsOneWidget);
    expect(find.byType(BugDescriptionScreen), findsNothing);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Jane Doe');
    await tester.enterText(fields.at(1), 'jane@x.com');
    await tester.enterText(fields.at(2), '9876543210');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await _frames(tester);
    expect(find.text('What went wrong?'), findsOneWidget);

    final bugFields = find.descendant(of: find.byType(BugDescriptionScreen), matching: find.byType(TextField));
    await tester.enterText(bugFields.at(0), 'Crash on pay');
    await tester.enterText(bugFields.at(1), 'The app crashes every time I tap pay.');
    await tester.tap(find.text('Critical'));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(BugDescriptionScreen), matching: find.text('Continue')));
    await _frames(tester);
    expect(find.byType(MediaCollectionScreen), findsOneWidget);
    expect(find.text('No attachments yet'), findsOneWidget);

    await tester.tap(find.text('Submit without media'));
    await _frames(tester);
    expect(find.byType(ThankYouScreen), findsOneWidget);
    expect(find.text('Thank you, Jane!'), findsOneWidget);

    final captured = verify(() => repo.submit(captureAny(), any())).captured.single as FeedbackDraft;
    expect(captured.severity, BugSeverity.critical);
    expect(captured.reporter.email, 'jane@x.com');

    // Auto-redirect after the countdown, with a cleared form.
    await tester.pump(ThankYouScreen.redirectAfter);
    await _frames(tester);
    await _frames(tester);
    expect(find.byType(ThankYouScreen), findsNothing);
    expect(find.text('Who is reporting?'), findsOneWidget);
    final nameField = tester.widget<TextField>(find.byType(TextField).first);
    expect(nameField.controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
    await _unmount(tester);
  });

  group('owner sheet export', () {
    late _MockBiometric bio;
    late _MockExporter exporter;

    setUp(() {
      bio = _MockBiometric();
      exporter = _MockExporter();
      when(() => repo.all()).thenAnswer((_) async => []);
      when(() => exporter.export(any())).thenAnswer(
        (_) async => const ExportResult(
          file: SavedFile(uri: 'content://x/9', publicPath: 'Download/Feedback/Exports/f.csv'),
          rowCount: 4,
        ),
      );
    });

    Widget sheetHarness() => MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => AuthBloc(auth, owners)..add(const AuthStarted())),
            BlocProvider(create: (_) => FeedbackFormBloc(_MockPicker(), repo)),
            BlocProvider(create: (_) => ExportBloc(repo, bio, exporter, _MockMediaStore())),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: const UserDetailsScreen()),
        );

    testWidgets('exports after biometric success', (tester) async {
      when(() => bio.authenticate(any()))
          .thenAnswer((_) async => const BiometricOutcome(BiometricResult.success));
      await tester.binding.setSurfaceSize(const Size(400, 900));
      await tester.pumpWidget(sheetHarness());
      await _frames(tester);
      await tester.tap(find.byType(OwnerAvatar));
      await _frames(tester);
      expect(find.text('Owner Person'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      await tester.tap(find.text('Export to CSV'));
      await _frames(tester);
      expect(find.text('Exported 4 entries'), findsOneWidget);
      expect(find.text('Download/Feedback/Exports/f.csv'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });

    testWidgets('shows an error and does not export when biometric fails', (tester) async {
      when(() => bio.authenticate(any())).thenAnswer(
        (_) async => const BiometricOutcome(BiometricResult.notAvailable, 'Set up a screen lock first.'),
      );
      await tester.binding.setSurfaceSize(const Size(400, 900));
      await tester.pumpWidget(sheetHarness());
      await _frames(tester);
      await tester.tap(find.byType(OwnerAvatar));
      await _frames(tester);
      await tester.tap(find.text('Export to CSV'));
      await _frames(tester);
      expect(find.text('Set up a screen lock first.'), findsOneWidget);
      verifyNever(() => exporter.export(any()));
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });
}

/// Several frames so pushed routes leave their offstage first frame and
/// transitions complete (pumpAndSettle never settles with looping effects).
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Repeating flutter_animate effects leave timers; unmount to cancel them.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}
