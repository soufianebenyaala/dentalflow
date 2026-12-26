import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/phone_call.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_record_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_form_page.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_facts.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The overview of a patient. The tabs of the design come with the features
/// they show.
class PatientPage extends StatelessWidget {
  const PatientPage({super.key, required this.createForm, required this.now});

  final CreatePatientForm createForm;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PatientRecordCubit>().state;
    if (state is! PatientRecordReady) {
      return DfPage(
        title: l10n.patientFile,
        scrollable: false,
        parent: _parent(context, l10n.patientFile),
        child: switch (state) {
          PatientRecordLoading() => Align(
            alignment: Alignment.topCenter,
            child: DfListSkeleton(label: l10n.openingData),
          ),
          PatientRecordFailed() => DfMessageState(
            icon: DfIcons.warning,
            title: l10n.patientsLoadFailed,
            body: l10n.errorStorage,
          ),
          _ => DfMessageState(
            icon: DfIcons.patients,
            title: l10n.patientMissingTitle,
            body: l10n.patientMissingBody,
          ),
        },
      );
    }
    final desktop = Breakpoint.isDesktop(context);
    final record = state.record;
    void edit() => openPatientForm(
      context,
      createForm,
      desktop: desktop,
      patientId: record.patient.id,
    );
    if (!desktop) return _Mobile(record, today: now(), onEdit: edit);
    return DfPage(
      title: l10n.patientFile,
      parent: _parent(context, record.patient.fullName),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 20,
        children: [
          SizedBox(
            width: 300,
            child: _IdentityCard(record, today: now(), onEdit: edit),
          ),
          Expanded(
            child: DfCard(child: _Timeline(record.timeline, today: now())),
          ),
        ],
      ),
    );
  }

  DfPageParent _parent(BuildContext context, String current) => (
    label: context.l10n.navPatients,
    current: current,
    onOpen: () => context.go(Routes.patients),
  );
}

String _subtitle(BuildContext context, Patient patient, DateTime today) => [
  if (patient.ageOn(today) case final age?) context.l10n.ageYears(age),
  context.l10n.fileLabel(patient),
].join(context.l10n.listSeparator);

List<(String, String)> _facts(
  BuildContext context,
  PatientSummary summary, {
  bool full = false,
}) {
  final l10n = context.l10n;
  final patient = summary.patient;
  final medication = patient.alertsOf(AlertKind.medication);
  final canSeeBilling = context.watch<AccessCubit>().can(Permission.billing);
  return [
    (
      l10n.phone,
      patient.phone == null ? l10n.notProvided : isolateLtr(patient.phone!),
    ),
    (
      l10n.birth,
      patient.birthDate == null
          ? l10n.notProvided
          : Dates.long(patient.birthDate!, l10n.localeName),
    ),
    if (patient.email case final email?) (l10n.patientEmail, isolateLtr(email)),
    if (patient.address != null || full)
      (l10n.address, patient.address ?? l10n.notProvided),
    (
      l10n.coverage,
      patient.coverage == null
          ? l10n.notProvided
          : l10n.coverageName(patient.coverage!),
    ),
    (
      l10n.currentMedication,
      medication.isEmpty
          ? l10n.noneMasculine
          : medication.map((alert) => alert.label).join('\n'),
    ),
    if (canSeeBilling)
      (l10n.filterBalance, summary.balance.format(l10n.localeName)),
  ];
}

Future<void> _call(BuildContext context, String number) async {
  final opened = await callPhone(number);
  if (opened || !context.mounted) return;
  showDfToast(context, context.l10n.callUnavailable(isolateLtr(number)));
}

class _Mobile extends StatelessWidget {
  const _Mobile(this.record, {required this.today, required this.onEdit});

  final PatientRecord record;
  final DateTime today;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Column(
        children: [
          _Header(record.patient, today: today, onEdit: onEdit),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                PatientAlerts(record.patient),
                const SizedBox(height: 20),
                _Timeline(record.timeline, today: today),
                const SizedBox(height: 20),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.contactDetails,
                    style: context.type.titleMedium,
                  ),
                ),
                const SizedBox(height: Space.md),
                DfCard(
                  padding: const EdgeInsets.symmetric(horizontal: Space.lg),
                  child: PatientFacts(_facts(context, record.summary)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.patient, {required this.today, required this.onEdit});

  final Patient patient;
  final DateTime today;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.sidebar,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.lg,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                DfIconButton(
                  icon: DfIcons.chevronLeft,
                  label: context.l10n.back,
                  color: OnNavy.text,
                  onPressed: () => context.go(Routes.patients),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: OnNavy.line),
                    borderRadius: BorderRadius.circular(Corner.control),
                  ),
                  child: DfIconButton(
                    icon: DfIcons.edit,
                    label: context.l10n.editPatient,
                    color: OnNavy.text,
                    onPressed: onEdit,
                  ),
                ),
              ],
            ),
            _Name(patient, today: today, onNavy: true),
            if (patient.phone case final phone?)
              OutlinedButton.icon(
                onPressed: () => _call(context, phone),
                icon: const DfIcon(DfIcons.phone, size: 18, color: OnNavy.text),
                label: Text(context.l10n.call),
                style: OutlinedButton.styleFrom(
                  foregroundColor: OnNavy.text,
                  textStyle: context.type.labelMedium,
                  minimumSize: const Size(0, 46),
                  side: const BorderSide(color: OnNavy.line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Corner.control),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Name extends StatelessWidget {
  const _Name(this.patient, {required this.today, this.onNavy = false});

  final Patient patient;
  final DateTime today;
  final bool onNavy;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 15,
    children: [
      DfInitials(patient.fullName, size: 64),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 3,
          children: [
            Semantics(
              header: true,
              child: Text(
                patient.fullName,
                style: context.type.titleLarge!.copyWith(
                  fontSize: onNavy ? 23 : null,
                  color: onNavy ? OnNavy.text : null,
                ),
              ),
            ),
            Text(
              _subtitle(context, patient, today),
              style: context.type.bodySmall!.copyWith(
                color: onNavy ? OnNavy.idle : null,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard(this.record, {required this.today, required this.onEdit});

  final PatientRecord record;
  final DateTime today;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final patient = record.patient;
    return DfCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          _Name(patient, today: today),
          PatientAlerts(patient),
          PatientFacts(_facts(context, record.summary, full: true)),
          Row(
            spacing: Space.sm,
            children: [
              if (patient.phone case final phone?)
                Expanded(
                  child: DfButton(
                    label: context.l10n.call,
                    icon: DfIcons.phone,
                    kind: DfButtonKind.secondary,
                    size: DfButtonSize.compact,
                    onPressed: () => _call(context, phone),
                  ),
                ),
              Expanded(
                child: DfButton(
                  label: context.l10n.edit,
                  icon: DfIcons.edit,
                  kind: DfButtonKind.secondary,
                  size: DfButtonSize.compact,
                  onPressed: onEdit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline(this.events, {required this.today});

  final List<TimelineEvent> events;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(l10n.timeline, style: context.type.titleMedium),
        ),
        const SizedBox(height: Space.md),
        if (events.isEmpty)
          Text(l10n.timelineEmpty, style: context.type.bodySmall),
        for (final (index, event) in events.indexed)
          _event(context, event, last: index == events.length - 1),
      ],
    );
  }

  Widget _event(
    BuildContext context,
    TimelineEvent event, {
    required bool last,
  }) {
    final l10n = context.l10n;
    final c = context.colors;
    final at = event.at.toLocal();
    final (icon, kind) = switch (event.kind) {
      TimelineKind.created => (DfIcons.document, l10n.timelineCreated),
      TimelineKind.appointment => (DfIcons.calendar, l10n.timelineVisit),
      TimelineKind.consultation => (
        DfIcons.stethoscope,
        l10n.timelineConsultation,
      ),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 13,
        children: [
          Column(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.quiet,
                  shape: BoxShape.circle,
                ),
                child: DfIcon(icon, size: 16, color: c.heading),
              ),
              if (!last) Expanded(child: Container(width: 2, color: c.line)),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: Space.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Dates.isSameDay(at, today)
                        ? l10n.today
                        : Dates.long(at, l10n.localeName),
                    style: context.type.bodySmall,
                  ),
                  Text(
                    event.label ?? kind,
                    style: context.type.titleSmall!.copyWith(color: c.text),
                  ),
                  if (event.label != null)
                    Text(kind, style: context.type.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
