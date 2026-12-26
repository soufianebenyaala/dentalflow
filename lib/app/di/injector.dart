import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dentalflow/app/config/app_config.dart';
import 'package:dentalflow/core/database/database_opener.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/documents/file_source.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/session/workspace.dart';
import 'package:dentalflow/core/sync/supabase_file_remote.dart';
import 'package:dentalflow/core/sync/supabase_sync_remote.dart';
import 'package:dentalflow/core/sync/sync_cubit.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/features/appointments/data/local_appointment_repository.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/authentication/data/device_biometrics.dart';
import 'package:dentalflow/features/authentication/data/secure_local_code_repository.dart';
import 'package:dentalflow/features/authentication/data/secure_session_storage.dart';
import 'package:dentalflow/features/authentication/data/supabase_auth_repository.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/billing/data/local_invoice_repository.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/dashboard/data/local_activity_repository.dart';
import 'package:dentalflow/features/dashboard/domain/activity.dart';
import 'package:dentalflow/features/documents/data/local_document_repository.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:dentalflow/features/inventory/data/local_inventory_repository.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/medical_records/data/audit_source.dart';
import 'package:dentalflow/features/medical_records/data/local_consultation_repository.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';
import 'package:dentalflow/features/odontogram/data/local_odontogram_repository.dart';
import 'package:dentalflow/features/odontogram/domain/odontogram_repository.dart';
import 'package:dentalflow/features/patients/data/local_patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/practice/data/supabase_practice_repository.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/prescriptions/data/local_prescription_repository.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription_repository.dart';
import 'package:dentalflow/features/settings/data/database_storage_repository.dart';
import 'package:dentalflow/features/settings/data/local_practice_settings_repository.dart';
import 'package:dentalflow/features/settings/data/shared_preferences_settings_repository.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/domain/local_storage.dart';
import 'package:dentalflow/features/settings/domain/practice_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:dentalflow/features/staff/data/staff_remote.dart';
import 'package:dentalflow/features/staff/data/synced_staff_repository.dart';
import 'package:dentalflow/features/staff/domain/staff_repository.dart';
import 'package:dentalflow/features/synchronization/data/local_sync_overview_repository.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:dentalflow/features/treatments/data/local_treatment_repository.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Used only inside `lib/app` and `main`. Everything else receives its
/// dependencies through constructors.
final GetIt getIt = GetIt.instance;

typedef NewId = String Function();
typedef Now = DateTime Function();

Future<void> configureDependencies(AppConfig config) async {
  await _registerCore(config);
  await _registerWorkspace();
  _registerRepositories();
  await _registerCubits();
}

Future<void> _registerCore(AppConfig config) async {
  const storage = FlutterSecureStorage();
  final supabase = await Supabase.initialize(
    url: config.supabaseUrl,
    publishableKey: config.supabasePublishableKey,
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(storage),
      pkceAsyncStorage: SecurePkceStorage(storage),
    ),
  );
  getIt
    ..registerSingleton<AppConfig>(config)
    ..registerSingleton<FlutterSecureStorage>(storage)
    ..registerSingleton<SupabaseClient>(supabase.client)
    ..registerSingleton<NewId>(const Uuid().v4)
    ..registerSingleton<Now>(DateTime.now);
}

Future<void> _registerWorkspace() async {
  final support = await getApplicationSupportDirectory();
  getIt
    ..registerSingleton<SyncRemote>(SupabaseSyncRemote(getIt()))
    ..registerSingleton(
      AccountWorkspace(
        opener: DatabaseOpener(
          directory: Directory(p.join(support.path, 'databases')),
          keys: SecureDatabaseKeyStore(getIt()),
          now: getIt<Now>(),
        ),
        remote: getIt(),
        files: SupabaseFileRemote(getIt()),
        connectivity: _connectivity,
        keepsFiles: () => getIt<SettingsCubit>().state.keepsFiles,
        newId: getIt<NewId>(),
        now: getIt<Now>(),
      ),
    )
    ..registerSingleton<Workspace>(getIt<AccountWorkspace>());
}

Stream<bool> _connectivity() => Connectivity().onConnectivityChanged.map(
  (results) => results.any((result) => result != ConnectivityResult.none),
);

void _registerRepositories() => getIt
  ..registerLazySingleton<AuthRepository>(
    () => SupabaseAuthRepository(
      getIt<SupabaseClient>().auth,
      getIt(),
      redirectUrl: AppConfig.authRedirectUrl,
    ),
  )
  ..registerLazySingleton<LocalCodeRepository>(
    () => SecureLocalCodeRepository(getIt(), now: getIt<Now>()),
  )
  ..registerLazySingleton<PracticeRepository>(
    () => SupabasePracticeRepository(getIt(), getIt()),
  )
  ..registerLazySingleton<AppointmentRepository>(
    () => LocalAppointmentRepository(getIt(), now: getIt<Now>()),
  )
  ..registerLazySingleton<ConsultationRepository>(
    () => LocalConsultationRepository(
      getIt(),
      SupabaseAuditSource(getIt()),
      now: getIt<Now>(),
    ),
  )
  ..registerLazySingleton<OdontogramRepository>(
    () => LocalOdontogramRepository(
      getIt(),
      newId: getIt<NewId>(),
      now: getIt<Now>(),
    ),
  )
  ..registerLazySingleton(
    () => LocalTreatmentRepository(getIt(), now: getIt<Now>()),
  )
  ..registerLazySingleton<ServiceRepository>(
    getIt.call<LocalTreatmentRepository>,
  )
  ..registerLazySingleton<TreatmentPlanRepository>(
    getIt.call<LocalTreatmentRepository>,
  )
  ..registerSingleton<DocumentOutput>(const SystemDocumentOutput())
  ..registerSingleton<FileSource>(const SystemFileSource())
  ..registerLazySingleton<InventoryRepository>(
    () => LocalInventoryRepository(
      getIt(),
      now: getIt<Now>(),
      newId: getIt<NewId>(),
    ),
  )
  ..registerLazySingleton<ActivityRepository>(
    () => LocalActivityRepository(getIt()),
  )
  ..registerLazySingleton<PracticeSettingsRepository>(
    () => LocalPracticeSettingsRepository(getIt()),
  )
  ..registerLazySingleton<LocalStorageRepository>(
    () => DatabaseStorageRepository(getIt()),
  )
  ..registerLazySingleton<SyncOverviewRepository>(
    () => LocalSyncOverviewRepository(getIt()),
  )
  ..registerLazySingleton<StaffRepository>(
    () => SyncedStaffRepository(
      getIt(),
      SupabaseStaffRemote(getIt()),
      now: getIt<Now>(),
    ),
  )
  ..registerLazySingleton<InvoiceRepository>(
    () => LocalInvoiceRepository(getIt(), now: getIt<Now>()),
  )
  ..registerLazySingleton<DocumentRepository>(
    () => LocalDocumentRepository(getIt(), now: getIt<Now>()),
  )
  ..registerLazySingleton(
    () => LocalPrescriptionRepository(getIt(), now: getIt<Now>()),
  )
  ..registerLazySingleton<PrescriptionRepository>(
    getIt.call<LocalPrescriptionRepository>,
  )
  ..registerLazySingleton<MedicationRepository>(
    getIt.call<LocalPrescriptionRepository>,
  )
  ..registerLazySingleton<PatientRepository>(
    () => LocalPatientRepository(
      getIt(),
      newId: getIt<NewId>(),
      now: getIt<Now>(),
    ),
  );

Future<void> _registerCubits() async {
  final preferences = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: SharedPreferencesSettingsRepository.keys,
    ),
  );
  getIt
    ..registerSingleton<DeviceSettingsRepository>(
      SharedPreferencesSettingsRepository(preferences),
    )
    ..registerSingleton(SettingsCubit(getIt()))
    ..registerSingleton(
      SyncCubit(
        getIt<AccountWorkspace>().syncStatuses,
        getIt<Workspace>().synchronize,
      ),
    )
    ..registerSingleton(
      SessionCubit(
        auth: getIt(),
        workspace: getIt(),
        practices: getIt(),
        codes: getIt(),
        biometrics: DeviceBiometrics(),
        lockAfter: () =>
            Duration(minutes: getIt<SettingsCubit>().state.lockMinutes),
        now: getIt<Now>(),
      ),
    );
}
