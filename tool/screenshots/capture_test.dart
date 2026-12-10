// Renders the app's screens to PNGs in docs/screenshots with real fonts.
//
//   flutter test tool/screenshots/capture_test.dart --update-goldens
//
// Kept out of test/ so it does not run with the normal suite.
import 'dart:io';

import 'package:feedback/blocs/auth/auth_bloc.dart';
import 'package:feedback/blocs/dashboard/dashboard_bloc.dart';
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
import 'package:feedback/ui/screens/dashboard_screen.dart';
import 'package:feedback/ui/screens/feedback_detail_screen.dart';
import 'package:feedback/ui/screens/login_screen.dart';
import 'package:feedback/ui/screens/media_collection_screen.dart';
import 'package:feedback/ui/screens/thank_you_screen.dart';
import 'package:feedback/ui/screens/user_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements AuthService {}

class _MockOwners extends Mock implements OwnerRepository {}

class _MockRepo extends Mock implements FeedbackRepository {}

class _MockBio extends Mock implements BiometricService {}

class _MockStore extends Mock implements MediaStoreService {}

class _MockPicker extends Mock implements MediaPickerService {}

class _MockExporter extends Mock implements CsvExportService {}

Future<void> _loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT']!;
  final dir = '$flutterRoot/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('$dir/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Roboto', [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-black.ttf',
  ]);
  await load('MaterialIcons', ['materialicons-regular.otf']);

  final jakarta = FontLoader('PlusJakartaSans');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    jakarta.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await jakarta.load();
}

final _now = DateTime.now();

FeedbackEntry _e(
  String id,
  String title,
  BugSeverity s,
  BugCategory c,
  Duration ago,
  String who, {
  int media = 0,
}) =>
    FeedbackEntry(
      id: id,
      ownerEmail: 'owner@gmail.com',
      ownerName: 'Aditi Sharma',
      reporter: Reporter(name: who, email: '${who.split(' ').first.toLowerCase()}@acme.co', phone: '+91 98765 43210'),
      title: title,
      category: c,
      severity: s,
      description: 'Open the cart, add two items and tap Pay. The screen freezes for a few seconds and then the '
          'app closes. Happens every time on mobile data.',
      deviceInfo: 'Google Pixel 8 · Android 15 (SDK 35)',
      createdAt: _now.subtract(ago),
      media: [
        for (var i = 0; i < media; i++)
          StoredMedia(
            fileName: '$id$i.jpg',
            mimeType: i == 2 ? 'video/mp4' : 'image/jpeg',
            kind: i == 2 ? MediaKind.video : MediaKind.image,
            uri: 'content://x/$id/$i',
            publicPath: 'Download/Feedback/Media/$id$i.jpg',
          ),
      ],
    );

final _entries = [
  _e('1', 'Search results load slowly', BugSeverity.medium, BugCategory.performance, const Duration(days: 9), 'Rahul Mehta'),
  _e('2', 'Profile photo overlaps name', BugSeverity.low, BugCategory.ui, const Duration(days: 5), 'Sara Khan'),
  _e('3', 'Coupon not applied at checkout', BugSeverity.high, BugCategory.functionality, const Duration(days: 2), 'Vikram Rao'),
  _e('4', 'Settings page text cut off', BugSeverity.low, BugCategory.ui, const Duration(hours: 20), 'Neha Joshi'),
  _e('5', 'App crashes when tapping Pay', BugSeverity.critical, BugCategory.crash, const Duration(hours: 3), 'Jane Cooper',
      media: 3),
];

final _owner = DeviceOwner(
  uid: 'u1',
  email: 'aditi.sharma@gmail.com',
  displayName: 'Aditi Sharma',
  registeredAt: DateTime(2026, 12, 1),
);

void main() {
  setUpAll(() async {
    await _loadFonts();
    registerFallbackValue(const AppUser(uid: '', email: '', displayName: ''));
  });

  late _MockAuth auth;
  late _MockOwners owners;
  late _MockRepo repo;
  late _MockBio bio;
  late _MockStore store;

  setUp(() {
    auth = _MockAuth();
    owners = _MockOwners();
    repo = _MockRepo();
    bio = _MockBio();
    store = _MockStore();
    when(() => auth.isAvailable).thenReturn(true);
    when(() => auth.currentUser).thenReturn(const AppUser(uid: 'u1', email: 'aditi.sharma@gmail.com', displayName: 'Aditi Sharma'));
    when(() => owners.claimOrVerify(any())).thenAnswer((_) async => OwnershipGranted(_owner, newlyRegistered: false));
    when(() => owners.currentOwner()).thenAnswer((_) async => _owner);
    when(() => repo.count()).thenAnswer((_) async => _entries.length);
    when(() => repo.all()).thenAnswer((_) async => _entries);
    when(() => bio.authenticate(any())).thenAnswer((_) async => const BiometricOutcome(BiometricResult.success));
    when(() => store.thumbnail(any(), any(), size: any(named: 'size'))).thenAnswer((_) async => null);
  });

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget home, {
    FeedbackFormState? form,
    bool signedIn = true,
    DashboardBloc? dashboard,
    Duration settle = const Duration(milliseconds: 1600),
  }) async {
    // flutter_test paints BoxShadows without blur unless this is off; it is
    // restored at the end so the test framework's invariant check passes.
    debugDisableShadows = false;
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    if (!signedIn) when(() => auth.currentUser).thenReturn(null);
    final formBloc = FeedbackFormBloc(_MockPicker(), repo);
    if (form != null) formBloc.emit(form); // ignore: invalid_use_of_visible_for_testing_member
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => AuthBloc(auth, owners)..add(const AuthStarted())),
          BlocProvider.value(value: formBloc),
          BlocProvider(
            create: (_) => ExportBloc(repo, bio, _MockExporter(), store)..add(const ExportOverviewRequested()),
          ),
          if (dashboard != null) BlocProvider.value(value: dashboard),
        ],
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.light(), home: home),
      ),
    );
    for (var t = Duration.zero; t < settle; t += const Duration(milliseconds: 100)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../docs/screenshots/$name.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
    debugDisableShadows = true;
  }

  testWidgets('1 login', (t) => shoot(t, '1_login', const LoginScreen(), signedIn: false));

  testWidgets('2 user details', (t) => shoot(
        t,
        '2_user_details',
        const UserDetailsScreen(),
        form: const FeedbackFormState(name: 'Jane Cooper', email: 'jane@acme.co'),
      ));

  testWidgets('3 bug description', (t) => shoot(
        t,
        '3_bug_description',
        const BugDescriptionScreen(),
        form: const FeedbackFormState(
          title: 'App crashes when tapping Pay',
          category: BugCategory.crash,
          severity: BugSeverity.critical,
          description: 'Open the cart, add two items and tap Pay. The screen freezes and the app closes.',
        ),
      ));

  testWidgets('4 media', (t) => shoot(t, '4_media', const MediaCollectionScreen()));

  testWidgets('5 thank you', (t) => shoot(t, '5_thank_you', const ThankYouScreen(reporterName: 'Jane Cooper'),
      settle: const Duration(milliseconds: 1500)));

  testWidgets('6 dashboard', (t) async {
    final d = DashboardBloc(repo, bio, store)..add(const DashboardOpened());
    await shoot(t, '6_dashboard', const DashboardScreen(), dashboard: d, settle: const Duration(milliseconds: 2000));
  });

  testWidgets('7 detail', (t) async {
    final d = DashboardBloc(repo, bio, store)..add(const DashboardOpened());
    await shoot(t, '7_detail', const FeedbackDetailScreen(id: '5'), dashboard: d);
  });

  testWidgets('8 dashboard locked', (t) async {
    when(() => bio.authenticate(any())).thenAnswer((_) async => const BiometricOutcome(BiometricResult.cancelled));
    final d = DashboardBloc(repo, bio, store)..add(const DashboardOpened());
    await shoot(t, '8_dashboard_locked', const DashboardScreen(), dashboard: d);
  });
}
