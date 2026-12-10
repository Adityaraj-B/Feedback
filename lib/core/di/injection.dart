import 'package:get_it/get_it.dart';

import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/dashboard/dashboard_bloc.dart';
import '../../blocs/export/export_bloc.dart';
import '../../blocs/feedback_form/feedback_form_bloc.dart';
import '../../data/db/database_service.dart';
import '../../data/repositories/feedback_repository.dart';
import '../../data/repositories/owner_repository.dart';
import '../../services/auth_service.dart';
import '../../services/biometric_service.dart';
import '../../services/csv_export_service.dart';
import '../../services/device_info_service.dart';
import '../../services/media_picker_service.dart';
import '../../services/media_store_service.dart';

final getIt = GetIt.instance;

/// Registers services as lazy singletons and BLoCs as factories.
void configureDependencies({required bool firebaseAvailable}) {
  getIt
    // Services
    ..registerLazySingleton<DatabaseService>(DatabaseService.new)
    ..registerLazySingleton<AuthService>(
      () => FirebaseAuthService(isAvailable: firebaseAvailable),
    )
    ..registerLazySingleton<BiometricService>(LocalAuthBiometricService.new)
    ..registerLazySingleton<MediaStoreService>(PlatformMediaStoreService.new)
    ..registerLazySingleton<MediaPickerService>(ImagePickerMediaService.new)
    ..registerLazySingleton<DeviceInfoService>(PlatformDeviceInfoService.new)
    ..registerLazySingleton<CsvExportService>(() => CsvExportService(getIt()))
    // Repositories
    ..registerLazySingleton<OwnerRepository>(() => OwnerRepository(getIt()))
    ..registerLazySingleton<FeedbackRepository>(
      () => FeedbackRepository(getIt(), getIt(), getIt()),
    )
    // BLoCs
    ..registerFactory<AuthBloc>(() => AuthBloc(getIt(), getIt()))
    ..registerFactory<FeedbackFormBloc>(() => FeedbackFormBloc(getIt(), getIt()))
    ..registerFactory<ExportBloc>(() => ExportBloc(getIt(), getIt(), getIt(), getIt()))
    ..registerFactory<DashboardBloc>(() => DashboardBloc(getIt(), getIt(), getIt()));
}
