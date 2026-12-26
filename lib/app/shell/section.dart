import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';

/// The sections of the application, in the order of the desktop sidebar. Their
/// index is also the index of their branch in the router.
enum AppSection {
  home(Routes.home, DfIcons.home),
  patients(Routes.patients, DfIcons.patients),
  agenda(Routes.agenda, DfIcons.calendar),
  odontogram(Routes.odontogram, DfIcons.tooth),
  treatments(Routes.treatments, DfIcons.star),
  clinical(Routes.clinical, DfIcons.stethoscope),
  prescriptions(Routes.prescriptions, DfIcons.prescription),
  documents(Routes.documents, DfIcons.image),
  invoices(Routes.invoices, DfIcons.document),
  payments(Routes.payments, DfIcons.card),
  inventory(Routes.inventory, DfIcons.box),
  reports(Routes.reports, DfIcons.chart),
  staff(Routes.staff, DfIcons.person),
  subscription(Routes.subscription, DfIcons.globe),
  settings(Routes.settings, DfIcons.settings),
  more(Routes.more, DfIcons.grid);

  const AppSection(this.path, this.icon);

  final String path;
  final DfIcons icon;

  static final sidebarTop = values.sublist(0, 12);
  static const sidebarBottom = [staff, subscription, settings];

  /// Sections with their own place in the mobile bar. The others are reached
  /// through "Plus".
  static const bottomBar = [home, patients, agenda, clinical, more];

  static final behindMore = [
    for (final s in values)
      if (!bottomBar.contains(s)) s,
  ];

  /// The entry of the mobile bar that leads to this section.
  AppSection get inBottomBar => switch (this) {
    odontogram || treatments || prescriptions => clinical,
    _ => bottomBar.contains(this) ? this : more,
  };

  DfIcons get mobileIcon => this == clinical ? DfIcons.tooth : icon;

  String label(AppLocalizations l10n) => switch (this) {
    home => l10n.navDashboard,
    patients => l10n.navPatients,
    agenda => l10n.navAgenda,
    odontogram => l10n.navOdontogram,
    treatments => l10n.navTreatments,
    clinical => l10n.navClinicalRecords,
    prescriptions => l10n.navPrescriptions,
    documents => l10n.navDocuments,
    invoices => l10n.navInvoices,
    payments => l10n.navPayments,
    inventory => l10n.navInventory,
    reports => l10n.navReports,
    staff => l10n.navStaff,
    subscription => l10n.navSubscription,
    settings => l10n.navSettings,
    more => l10n.navMore,
  };

  String shortLabel(AppLocalizations l10n) => switch (this) {
    home => l10n.navHome,
    clinical => l10n.navClinical,
    _ => label(l10n),
  };
}
