import 'package:bloc_test/bloc_test.dart';
import 'package:feedback/blocs/auth/auth_bloc.dart';
import 'package:feedback/blocs/dashboard/dashboard_bloc.dart';
import 'package:feedback/blocs/export/export_bloc.dart';
import 'package:feedback/core/theme/app_theme.dart';
import 'package:feedback/data/models/models.dart';
import 'package:feedback/data/repositories/feedback_repository.dart';
import 'package:feedback/data/repositories/owner_repository.dart';
import 'package:feedback/services/auth_service.dart';
import 'package:feedback/services/biometric_service.dart';
import 'package:feedback/services/csv_export_service.dart';
import 'package:feedback/services/media_store_service.dart';
import 'package:feedback/ui/screens/dashboard_screen.dart';
import 'package:feedback/ui/screens/feedback_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepo extends Mock implements FeedbackRepository {}

class _MockBiometric extends Mock implements BiometricService {}

class _MockMediaStore extends Mock implements MediaStoreService {}

class _MockAuth extends Mock implements AuthService {}

class _MockOwners extends Mock implements OwnerRepository {}

class _MockExporter extends Mock implements CsvExportService {}

final _now = DateTime(2026, 12, 8, 12);

FeedbackEntry _entry(
  String id, {
  required BugSeverity severity,
  required BugCategory category,
  required int daysAgo,
  String title = 'Crash on pay',
  String reporter = 'Jane Doe',
  int media = 0,
}) =>
    FeedbackEntry(
      id: id,
      ownerEmail: 'owner@gmail.com',
      ownerName: 'Owner',
      reporter: Reporter(name: reporter, email: '${reporter.split(' ').first.toLowerCase()}@x.com', phone: '9876543210'),
      title: title,
      category: category,
      severity: severity,
      description: 'Steps: open the app, tap the button, watch it fail.',
      deviceInfo: 'Pixel 8 · Android 15',
      createdAt: _now.subtract(Duration(days: daysAgo)),
      media: [
        for (var i = 0; i < media; i++)
          StoredMedia(
            fileName: '$id-$i.jpg',
            mimeType: 'image/jpeg',
            kind: MediaKind.image,
            uri: 'content://x/$id/$i',
            publicPath: 'Download/Feedback/Media/$id-$i.jpg',
          ),
      ],
    );

// Oldest first, as the repository returns them.
final _entries = [
  _entry('a', severity: BugSeverity.low, category: BugCategory.ui, daysAgo: 20, title: 'Button misaligned'),
  _entry('b', severity: BugSeverity.critical, category: BugCategory.crash, daysAgo: 3, media: 2),
  _entry(
    'c',
    severity: BugSeverity.high,
    category: BugCategory.performance,
    daysAgo: 1,
    title: 'Slow search',
    reporter: 'Raj Kumar',
  ),
];

void main() {
  setUpAll(() => registerFallbackValue(<FeedbackEntry>[]));

  late _MockRepo repo;
  late _MockBiometric bio;
  late _MockMediaStore store;

  setUp(() {
    repo = _MockRepo();
    bio = _MockBiometric();
    store = _MockMediaStore();
    when(() => repo.all()).thenAnswer((_) async => _entries);
    when(() => repo.count()).thenAnswer((_) async => 3);
    when(() => bio.authenticate(any())).thenAnswer((_) async => const BiometricOutcome(BiometricResult.success));
    when(() => store.thumbnail(any(), any(), size: any(named: 'size'))).thenAnswer((_) async => null);
  });

  DashboardBloc build() => DashboardBloc(repo, bio, store, clock: () => _now);

  group('DashboardBloc', () {
    blocTest<DashboardBloc, DashboardState>(
      'stays locked and shows why when biometrics are unavailable',
      build: () {
        when(() => bio.authenticate(any())).thenAnswer(
          (_) async => const BiometricOutcome(BiometricResult.notAvailable, 'Set up a screen lock'),
        );
        return build();
      },
      act: (b) => b.add(const DashboardOpened()),
      expect: () => [
        isA<DashboardState>().having((s) => s.status, 'status', DashboardStatus.unlocking),
        isA<DashboardState>()
            .having((s) => s.status, 'status', DashboardStatus.locked)
            .having((s) => s.message, 'message', 'Set up a screen lock'),
      ],
      verify: (_) => verifyNever(() => repo.all()),
    );

    blocTest<DashboardBloc, DashboardState>(
      'unlocks, loads newest first and computes stats',
      build: build,
      act: (b) => b.add(const DashboardOpened()),
      skip: 2,
      expect: () => [
        isA<DashboardState>()
            .having((s) => s.status, 'status', DashboardStatus.ready)
            .having((s) => s.entries.map((e) => e.id), 'order', ['c', 'b', 'a'])
            .having((s) => s.stats.total, 'total', 3)
            .having((s) => s.stats.thisWeek, 'week', 2)
            .having((s) => s.stats.urgent, 'urgent', 2)
            .having((s) => s.stats.withMedia, 'media', 1)
            .having((s) => s.stats.byCategory[BugCategory.crash], 'crash', 1),
      ],
    );

    blocTest<DashboardBloc, DashboardState>(
      'filters by search, severity and category',
      build: build,
      seed: () => DashboardState(
        status: DashboardStatus.ready,
        entries: _entries.reversed.toList(),
      ),
      act: (b) => b
        ..add(const DashboardQueryChanged('raj'))
        ..add(const DashboardQueryChanged(''))
        ..add(const DashboardSeverityFilterChanged(BugSeverity.critical))
        ..add(const DashboardSeverityFilterChanged(null))
        ..add(const DashboardCategoryFilterChanged(BugCategory.ui)),
      expect: () => [
        isA<DashboardState>().having((s) => s.visible.map((e) => e.id), 'q', ['c']),
        isA<DashboardState>().having((s) => s.visible.length, 'all', 3),
        isA<DashboardState>().having((s) => s.visible.map((e) => e.id), 'sev', ['b']),
        isA<DashboardState>().having((s) => s.visible.length, 'all', 3),
        isA<DashboardState>().having((s) => s.visible.map((e) => e.id), 'cat', ['a']),
      ],
    );

    blocTest<DashboardBloc, DashboardState>(
      'delete removes the entry, updates stats and signals deletedId',
      build: () {
        when(() => repo.delete('b')).thenAnswer((_) async => 0);
        return build();
      },
      seed: () => DashboardState(
        status: DashboardStatus.ready,
        entries: _entries.reversed.toList(),
        stats: DashboardStats.from(_entries, _now),
      ),
      act: (b) => b.add(const DashboardEntryDeleted('b')),
      expect: () => [
        isA<DashboardState>()
            .having((s) => s.entries.map((e) => e.id), 'left', ['c', 'a'])
            .having((s) => s.stats.urgent, 'urgent', 1)
            .having((s) => s.deletedId, 'deleted', 'b')
            .having((s) => s.message, 'message', 'Entry deleted'),
      ],
    );
  });

  group('DashboardScreen', () {
    late _MockAuth auth;
    late _MockOwners owners;

    setUp(() {
      auth = _MockAuth();
      owners = _MockOwners();
      when(() => auth.isAvailable).thenReturn(true);
      when(() => auth.currentUser).thenReturn(null);
      when(() => owners.currentOwner()).thenAnswer((_) async => null);
    });

    Widget harness(DashboardBloc dashboard) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => AuthBloc(auth, owners)),
            BlocProvider(create: (_) => ExportBloc(repo, bio, _MockExporter(), store)),
            BlocProvider.value(value: dashboard),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: const DashboardScreen()),
        );

    Future<void> frames(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    testWidgets('unlock, stats, search, detail and delete', (tester) async {
      when(() => repo.delete('b')).thenAnswer((_) async => 0);
      await tester.binding.setSurfaceSize(const Size(400, 2400));
      final bloc = build();
      await tester.pumpWidget(harness(bloc));
      await frames(tester);

      // Locked until the owner authenticates.
      expect(find.text('Owner access only'), findsOneWidget);
      await tester.tap(find.text('Unlock dashboard'));
      await frames(tester);

      expect(find.text('3 reports collected on this device'), findsOneWidget);
      expect(find.text('Total reports'), findsOneWidget);
      expect(find.text('High & critical'), findsOneWidget);
      expect(find.text('Slow search'), findsOneWidget);
      expect(find.text('Button misaligned'), findsOneWidget);

      // Search narrows the list.
      await tester.enterText(find.byType(TextField), 'misaligned');
      await frames(tester);
      expect(find.text('Slow search'), findsNothing);
      expect(find.text('Button misaligned'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await frames(tester);

      // Open the critical crash report and delete it.
      await tester.tap(find.text('Crash on pay'));
      await frames(tester);
      expect(find.byType(FeedbackDetailScreen), findsOneWidget);
      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.text('Attachments'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete report'));
      await frames(tester);
      expect(find.text('Delete this report?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await frames(tester);
      await frames(tester);

      expect(find.byType(FeedbackDetailScreen), findsNothing);
      expect(find.text('Crash on pay'), findsNothing);
      expect(find.text('2 reports collected on this device'), findsOneWidget);
      verify(() => repo.delete('b')).called(1);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
