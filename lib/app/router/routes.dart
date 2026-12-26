/// Every path of the application. Widgets navigate with these constants.
abstract final class Routes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';
  static const unlock = '/unlock';
  static const setup = '/setup';

  /// Signing in again without leaving the work, when the session expired.
  static const renewSession = '/renew-session';

  static const home = '/home';
  static const patients = '/patients';
  static const newPatient = '/patients/new';
  static String patient(String id) => '/patients/$id';
  static String editPatient(String id) => '/patients/$id/edit';
  static const agenda = '/agenda';
  static String newAppointment({String? patientId, DateTime? start}) => Uri(
    path: '/agenda/new',
    queryParameters: {
      'patient': ?patientId,
      'start': ?start?.toIso8601String(),
    },
  ).toString();
  static String appointment(String id) => '/agenda/$id';
  static String editAppointment(String id) => '/agenda/$id/edit';
  static const clinical = '/clinical';
  static const clinicalPatients = '/clinical/patients';
  static String clinicalHistory(String patientId) =>
      '/clinical/patients/$patientId';
  static const _consultations = '/clinical/consultations';
  static String newConsultation({
    String? patientId,
    String? appointmentId,
    String? amendsId,
  }) {
    final query = {
      'patient': ?patientId,
      'appointment': ?appointmentId,
      'amends': ?amendsId,
    };
    return Uri(
      path: '$_consultations/new',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  static String consultation(String id) => '$_consultations/$id';

  /// Pages with their own actions at the bottom: the bar of mobile leaves them
  /// the place.
  static bool hidesBar(Uri uri) =>
      uri.path == newProduct ||
      (uri.path.startsWith('$_consultations/') ||
              uri.path.startsWith('$prescriptions/') ||
              uri.path.startsWith('$invoices/') ||
              uri.path.startsWith('$payments/') ||
              uri.path.startsWith('$inventory/') ||
              uri.path == permissions ||
              uri.path.startsWith('$sync/') ||
              uri.path.startsWith('$documents/') &&
                  uri.pathSegments.length > 2) &&
          (!uri.path.endsWith('/new') || uri.hasQuery);
  static const odontogram = '/odontogram';

  /// [from] is the page to go back to, when it is not the choice of a patient.
  static String odontogramOf(String patientId, {String? from}) => Uri(
    path: '/odontogram/$patientId',
    queryParameters: from == null ? null : {'from': from},
  ).toString();
  static const treatments = '/treatments';
  static const catalog = '/treatments/catalog';
  static const plans = '/treatments/plans';
  static const doneCare = '/treatments/done';
  static const planPatients = '/treatments/patients';
  static String plansOf(String patientId) => '$planPatients/$patientId';
  static String plan(String id) => '$plans/$id';
  static String planItem(String planId, String itemId) =>
      '$plans/$planId/$itemId';
  static const prescriptions = '/prescriptions';
  static const _newPrescription = '/prescriptions/new';

  /// Without a patient or a copy, the page asks for the patient first.
  static String newPrescription({
    String? patientId,
    String? consultationId,
    String? copyOf,
  }) {
    final query = {
      'patient': ?patientId,
      'consultation': ?consultationId,
      'copy': ?copyOf,
    };
    return Uri(
      path: _newPrescription,
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  static String prescription(String id) => '/prescriptions/$id';
  static const documents = '/documents';
  static String documentsOf(String patientId) => '$documents/$patientId';
  static String document(String patientId, String id) =>
      '$documents/$patientId/$id';
  static const invoices = '/invoices';

  /// With a patient, their finished treatments are proposed. With a plan, only
  /// those of this plan.
  static String newInvoice({String? patientId, String? planId}) {
    final query = {'patient': ?patientId, 'plan': ?planId};
    return Uri(
      path: '/invoices/new',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  static String invoice(String id) => '/invoices/$id';
  static String editInvoice(String id) => '/invoices/$id/edit';
  static const payments = '/payments';
  static String payment(String id) => '/payments/$id';
  static const inventory = '/inventory';
  static const newProduct = '/inventory/new';
  static String product(String id) => '/inventory/$id';
  static String editProduct(String id) => '/inventory/$id/edit';
  static const reports = '/reports';
  static const staff = '/staff';
  static const permissions = '/staff/permissions';
  static const subscription = '/subscription';
  static const settings = '/settings';
  static const sync = '/settings/sync';
  static String syncConflict(int seq) => '$sync/conflict/$seq';

  /// Signs in again, then comes back to [from].
  static String renewSessionFrom(String from) =>
      Uri(path: renewSession, queryParameters: {'from': from}).toString();
  static String settingsOf(String section) => '$settings/$section';
  static const more = '/more';
}
