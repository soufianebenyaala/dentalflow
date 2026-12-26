import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_form_page.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class PatientsPage extends StatelessWidget {
  const PatientsPage({super.key, required this.createForm, required this.now});

  final CreatePatientForm createForm;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final desktop = Breakpoint.isDesktop(context);
    void add() => openPatientForm(context, createForm, desktop: desktop);
    return DfPage(
      title: l10n.navPatients,
      scrollable: desktop,
      actions: [
        if (desktop)
          DfButton(label: l10n.addPatient, icon: DfIcons.plus, onPressed: add)
        else
          DfIconButton(
            icon: DfIcons.plus,
            label: l10n.addPatient,
            filled: true,
            onPressed: add,
          ),
      ],
      child: desktop
          ? _DesktopList(onAdd: add, today: now())
          : _MobileList(onAdd: add, today: now()),
    );
  }
}

class _MobileList extends StatelessWidget {
  const _MobileList({required this.onAdd, required this.today});

  final VoidCallback onAdd;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PatientListCubit>().state;
    final instead = _insteadOfRows(context, state, onAdd);
    final rows = state.recent;
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(child: _Search(label: context.l10n.searchPatient)),
        const SliverToBoxAdapter(child: SizedBox(height: 14)),
        const SliverToBoxAdapter(child: _Filters()),
        const SliverToBoxAdapter(child: SizedBox(height: 14)),
        if (instead != null)
          SliverToBoxAdapter(child: instead)
        else ...[
          SliverToBoxAdapter(
            child: Row(
              spacing: Space.sm,
              children: [
                Flexible(
                  child: Text(
                    state.isNarrowed
                        ? context.l10n.searchResults
                        : context.l10n.recentPatients,
                    style: context.type.titleMedium,
                  ),
                ),
                Text('${rows.length}', style: context.type.bodySmall),
              ],
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          DecoratedSliver(
            decoration: BoxDecoration(
              color: context.colors.surface,
              borderRadius: BorderRadius.circular(Corner.card),
              border: Border.all(color: context.colors.line),
            ),
            sliver: SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Space.lg),
              sliver: SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (_, index) => _PatientRow(
                  rows[index],
                  today: today,
                  last: index == rows.length - 1,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PatientRow extends StatelessWidget {
  const _PatientRow(this.summary, {required this.today, required this.last});

  final PatientSummary summary;
  final DateTime today;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final PatientSummary(:patient, :balance) = summary;
    final c = context.colors;
    final small = context.type.bodySmall!;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => context.go(Routes.patient(patient.id)),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: last
              ? null
              : BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
          child: Row(
            spacing: 13,
            children: [
              DfInitials(patient.fullName, size: 44),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      patient.fullName,
                      style: context.type.titleSmall!.copyWith(color: c.text),
                    ),
                    Text(
                      [
                        if (patient.ageOn(today) case final age?)
                          context.l10n.ageYears(age),
                        if (patient.phone case final phone?) isolateLtr(phone),
                      ].join(context.l10n.listSeparator),
                      style: small,
                    ),
                    if (patient.alerts.isNotEmpty) _AlertLine(patient),
                  ],
                ),
              ),
              if (balance.millimes > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(context.l10n.remainingShort, style: small),
                    Text(
                      balance.format(context.l10n.localeName),
                      style: small.copyWith(
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The first alert, an allergy when there is one, and how many follow.
class _AlertLine extends StatelessWidget {
  const _AlertLine(this.patient);

  final Patient patient;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onAttention;
    final more = patient.alerts.length - 1;
    return Row(
      spacing: 5,
      children: [
        DfIcon(DfIcons.warning, size: 14, color: color),
        Flexible(
          child: Text(
            context.l10n.alertLabel(patient.alerts.first),
            overflow: TextOverflow.ellipsis,
            style: context.type.labelMedium!.copyWith(
              fontSize: 13.5,
              color: color,
            ),
          ),
        ),
        if (more > 0)
          Text(
            '+$more',
            style: context.type.labelMedium!.copyWith(
              fontSize: 13.5,
              color: color,
            ),
          ),
      ],
    );
  }
}

class _DesktopList extends StatelessWidget {
  const _DesktopList({required this.onAdd, required this.today});

  final VoidCallback onAdd;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PatientListCubit>().state;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xl,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: Space.md,
          children: [
            SizedBox(width: 320, child: _Search(label: l10n.search)),
            const Expanded(child: _Filters()),
          ],
        ),
        _insteadOfRows(context, state, onAdd) ?? _table(context, state),
        if (state.found.length > PatientListState.pageSize) _Pages(state),
      ],
    );
  }

  Widget _table(BuildContext context, PatientListState state) {
    final l10n = context.l10n;
    final cubit = context.read<PatientListCubit>();
    final canSeeBilling = context.watch<AccessCubit>().can(Permission.billing);
    return DfTable<PatientSummary>(
      rows: state.pageRows,
      sortedBy: state.sort,
      ascending: state.ascending,
      onSort: (key) => cubit.sortBy(key as PatientSort),
      onOpen: (row) => context.go(Routes.patient(row.patient.id)),
      columns: [
        DfColumn(
          label: l10n.columnPatient,
          flex: 28,
          sortKey: PatientSort.name,
          cell: (context, row) => Row(
            spacing: 11,
            children: [
              DfInitials(row.patient.fullName),
              Flexible(
                child: Text(
                  row.patient.fullName,
                  style: context.type.titleSmall!.copyWith(
                    fontSize: 14.5,
                    color: context.colors.text,
                  ),
                ),
              ),
            ],
          ),
        ),
        DfColumn(
          label: l10n.columnAge,
          flex: 10,
          sortKey: PatientSort.age,
          cell: (_, row) => Text(switch (row.patient.ageOn(today)) {
            final age? => l10n.ageYears(age),
            null => '',
          }),
        ),
        DfColumn(
          label: l10n.phone,
          flex: 16,
          cell: (_, row) => Text(isolateLtr(row.patient.phone ?? '')),
        ),
        DfColumn(
          label: l10n.filterAlert,
          flex: 21,
          cell: (_, row) => row.patient.alerts.isEmpty
              ? const SizedBox.shrink()
              : _AlertLine(row.patient),
        ),
        DfColumn(
          label: l10n.lastVisit,
          flex: 14,
          sortKey: PatientSort.lastVisit,
          cell: (_, row) => Text(switch (row.lastVisit?.toLocal()) {
            final day? => Dates.long(day, l10n.localeName),
            null => '',
          }),
        ),
        if (canSeeBilling)
          DfColumn(
            label: l10n.filterBalance,
            flex: 13,
            end: true,
            sortKey: PatientSort.balance,
            cell: (_, row) => Text(row.balance.format(l10n.localeName)),
          ),
      ],
    );
  }
}

class _Pages extends StatelessWidget {
  const _Pages(this.state);

  final PatientListState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PatientListCubit>();
    final PatientListState(:page, :lastPage) = state;
    final first = page * PatientListState.pageSize;
    return Row(
      spacing: Space.md,
      children: [
        Expanded(
          child: Text(
            isolateLtr(
              '${first + 1} - ${first + state.pageRows.length}'
              ' / ${state.found.length}',
            ),
            style: context.type.bodySmall,
          ),
        ),
        DfButton(
          label: context.l10n.previous,
          icon: DfIcons.chevronLeft,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.compact,
          onPressed: page == 0 ? null : () => cubit.openPage(page - 1),
        ),
        DfButton(
          label: context.l10n.next,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.compact,
          onPressed: page == lastPage ? null : () => cubit.openPage(page + 1),
        ),
      ],
    );
  }
}

class _Search extends StatelessWidget {
  const _Search({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => DfTextField(
    label: label,
    hint: context.l10n.searchPatientHint,
    initialValue: context.read<PatientListCubit>().state.query,
    textInputAction: TextInputAction.search,
    onChanged: context.read<PatientListCubit>().search,
  );
}

class _Filters extends StatelessWidget {
  const _Filters();

  @override
  Widget build(BuildContext context) {
    final filter = context.select((PatientListCubit c) => c.state.filter);
    final canSeeBilling = context.watch<AccessCubit>().can(Permission.billing);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: Space.sm,
        children: [
          for (final option in PatientFilter.values)
            if (option != PatientFilter.balanceDue || canSeeBilling)
              DfChip(
                label: context.l10n.filterName(option),
                selected: option == filter,
                exclusive: true,
                onTap: () => context.read<PatientListCubit>().filterBy(option),
              ),
        ],
      ),
    );
  }
}

/// Loading, failure and empty states. Null when there are rows.
Widget? _insteadOfRows(
  BuildContext context,
  PatientListState state,
  VoidCallback onAdd,
) {
  final l10n = context.l10n;
  if (state.failed) {
    return DfMessageState(
      icon: DfIcons.warning,
      title: l10n.patientsLoadFailed,
      body: l10n.errorStorage,
      action: DfButton(
        label: l10n.retry,
        onPressed: context.read<PatientListCubit>().load,
      ),
    );
  }
  if (state.patients == null) return DfListSkeleton(label: l10n.openingData);
  if (state.found.isNotEmpty) return null;
  final none = state.patients!.isEmpty;
  return DfMessageState(
    icon: none ? DfIcons.patients : DfIcons.search,
    title: none ? l10n.noPatientTitle : l10n.noPatientFoundTitle,
    body: none ? l10n.noPatientBody : l10n.noPatientFoundBody,
    action: DfButton(
      label: l10n.addPatient,
      icon: DfIcons.plus,
      onPressed: onAdd,
    ),
  );
}
