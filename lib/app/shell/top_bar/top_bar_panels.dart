import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/shell/top_bar/top_bar_cubits.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// Closes the panel, then opens the page.
void _open(BuildContext context, String location) {
  final router = GoRouter.of(context);
  Navigator.pop(context);
  router.go(location);
}

class SearchPanel extends StatelessWidget {
  const SearchPanel({super.key, required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<SearchCubit>().state;
    final rows = <({DfIcons icon, String title, String detail, String to})>[
      for (final patient in state.patients)
        (
          icon: DfIcons.patients,
          title: patient.fullName,
          detail: switch (patient.ageOn(today)) {
            null => '',
            final age => l10n.ageYears(age),
          },
          to: Routes.patient(patient.id),
        ),
      for (final invoice in state.invoices)
        (
          icon: DfIcons.document,
          title: l10n.invoiceName(invoice),
          detail: invoice.patientName,
          to: Routes.invoice(invoice.id),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        DfTextField(
          label: l10n.topSearchLabel,
          hint: l10n.topSearchHint,
          autofocus: true,
          onChanged: context.read<SearchCubit>().search,
          onSubmitted: () {
            if (rows.firstOrNull case final first?) _open(context, first.to);
          },
        ),
        if (rows.isEmpty && state.isReady)
          Text(l10n.topSearchNone, style: context.type.bodySmall)
        else
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final (index, row) in rows.indexed)
                  DfListRow(
                    leading: DfIcon(
                      row.icon,
                      size: 19,
                      color: context.colors.secondary,
                    ),
                    title: row.title,
                    trailing: Text(row.detail, style: context.type.bodySmall),
                    last: index == rows.length - 1,
                    onTap: () => _open(context, row.to),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// What the person may create, in the order of a visit.
List<({DfIcons icon, String label, String to})> creationsOf(
  AppLocalizations l10n,
  Set<Permission> access,
) => [
  for (final (permission, icon, label, to) in [
    (Permission.patients, DfIcons.patients, l10n.newPatient, Routes.newPatient),
    (
      Permission.agenda,
      DfIcons.calendar,
      l10n.newAppointment,
      Routes.newAppointment(),
    ),
    (
      Permission.clinicalNotes,
      DfIcons.stethoscope,
      l10n.topStartConsultation,
      Routes.newConsultation(),
    ),
    (
      Permission.billing,
      DfIcons.document,
      l10n.topCreateInvoice,
      Routes.newInvoice(),
    ),
    (
      Permission.prescriptions,
      DfIcons.prescription,
      l10n.newPrescription,
      Routes.newPrescription(),
    ),
  ])
    if (access.contains(permission)) (icon: icon, label: label, to: to),
];

class CreatePanel extends StatelessWidget {
  const CreatePanel({super.key, required this.access, required this.shortcut});

  final Set<Permission> access;

  /// Of the new patient.
  final String shortcut;

  @override
  Widget build(BuildContext context) {
    final creations = creationsOf(context.l10n, access);
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          for (final (index, creation) in creations.indexed)
            DfListRow(
              icon: creation.icon,
              title: creation.label,
              trailing: creation.to == Routes.newPatient
                  ? ShortcutLabel(shortcut)
                  : null,
              last: index == creations.length - 1,
              onTap: () => _open(context, creation.to),
            ),
        ],
      ),
    );
  }
}

class NotificationsPanel extends StatelessWidget {
  const NotificationsPanel({super.key});

  static const _invoices = 5;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<NotificationsCubit>().state;
    final unpaid = state.unpaid;
    if (!state.isReady) return DfListSkeleton(label: l10n.openingData);
    final rows =
        <({DfIcons icon, DfTone tone, String title, String detail, String to})>[
          for (final appointment in state.waiting)
            (
              icon: DfIcons.clock,
              tone: DfTone.active,
              title: l10n.topArrived(isolate(appointment.patientName)),
              detail: l10n.topArrivedAt(
                isolateLtr(DateFormat('HH:mm').format(appointment.start)),
              ),
              to: Routes.appointment(appointment.id),
            ),
          for (final product in state.outOfStock)
            (
              icon: DfIcons.box,
              tone: DfTone.alert,
              title: l10n.topOutOfStock(isolate(product.name)),
              detail: l10n.topThreshold(product.threshold),
              to: Routes.product(product.id),
            ),
          for (final invoice in unpaid.take(_invoices))
            (
              icon: DfIcons.document,
              tone: DfTone.attention,
              title: l10n.topUnpaid(state.today.difference(invoice.day).inDays),
              detail: l10n.topUnpaidOf(
                isolate(invoice.patientName),
                l10n.money(invoice.due),
              ),
              to: Routes.invoice(invoice.id),
            ),
        ];
    final more = unpaid.length - _invoices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        if (state.failed)
          DfAlert(
            title: l10n.topLoadFailed,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          )
        else if (rows.isEmpty)
          DfListRow(
            icon: DfIcons.check,
            title: l10n.topNoNotification,
            subtitle: l10n.topNoNotificationBody,
            last: true,
          ),
        if (rows.isNotEmpty)
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final (index, row) in rows.indexed)
                  DfListRow(
                    leading: _Dot(icon: row.icon, tone: row.tone),
                    title: row.title,
                    subtitle: row.detail,
                    last: index == rows.length - 1,
                    onTap: () => _open(context, row.to),
                  ),
              ],
            ),
          ),
        if (more > 0)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: InkWell(
              onTap: () => _open(context, Routes.invoices),
              child: Text(
                l10n.topMoreUnpaid(more),
                style: context.type.labelMedium!.copyWith(
                  color: context.colors.link,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.icon, required this.tone});

  final DfIcons icon;
  final DfTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context.colors, tone);
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(11),
      ),
      child: DfIcon(icon, color: foreground),
    );
  }
}

/// "Ctrl K", as a key.
class ShortcutLabel extends StatelessWidget {
  const ShortcutLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: context.colors.page,
      border: Border.all(color: context.colors.line),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      text,
      textDirection: TextDirection.ltr,
      style: context.type.labelSmall!.copyWith(
        fontSize: 12,
        color: context.colors.secondary,
      ),
    ),
  );
}
