import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_switch.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/settings/presentation/cubit/practice_settings_cubit.dart';
import 'package:dentalflow/features/settings/presentation/widgets/settings_form.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

const _noon = 12 * 60;

/// A day has a morning and an afternoon. A day without a break is a long
/// morning.
extension on OpeningHours {
  OpeningPeriod? morning(int day) =>
      onWeekday(day).where((period) => period.start < _noon).firstOrNull;

  OpeningPeriod? afternoon(int day) =>
      onWeekday(day).where((period) => period.start >= _noon).firstOrNull;
}

/// The hours of the week.
class HoursForm extends StatefulWidget {
  const HoursForm(this.saved, {super.key});

  final OpeningHours saved;

  @override
  State<HoursForm> createState() => _HoursFormState();
}

class _HoursFormState extends State<HoursForm> {
  late OpeningHours _hours = widget.saved;

  static final _monday = DateTime.utc(2027, 1, 4);

  String _dayName(int day) => Dates.weekday(
    _monday.add(Duration(days: day - 1)),
    context.l10n.localeName,
  );

  Future<void> _edit(int day, {required bool morning}) async {
    final l10n = context.l10n;
    final answer = await showDfPanel<({OpeningPeriod? period, bool week})>(
      context,
      title: [
        _dayName(day),
        if (morning) l10n.hoursMorning else l10n.hoursAfternoon,
      ].join(l10n.listSeparator),
      builder: (_) => _PeriodForm(
        period: morning ? _hours.morning(day) : _hours.afternoon(day),
        morning: morning,
        other: morning ? _hours.afternoon(day) : _hours.morning(day),
        isWeekday: day <= DateTime.friday,
      ),
    );
    if (answer == null || !mounted) return;
    setState(() {
      for (final each
          in answer.week ? [for (var d = 1; d <= 5; d++) d] : [day]) {
        final other = morning ? _hours.afternoon(each) : _hours.morning(each);
        final period = answer.period;
        // On another day of the week, the other half may be in the way.
        final keepsOther =
            other != null &&
            (period == null ||
                other.start >= period.end ||
                period.start >= other.end);
        _hours = _hours.withDay(each, [
          if (morning) ?period,
          if (keepsOther) other,
          if (!morning) ?period,
        ]);
      }
    });
  }

  Widget _period(int day, {required bool morning}) {
    final l10n = context.l10n;
    final period = morning ? _hours.morning(day) : _hours.afternoon(day);
    final text = period == null
        ? l10n.closed
        : l10n.hoursRange(
            isolateLtr(OpeningHours.formatMinute(period.start)),
            isolateLtr(OpeningHours.formatMinute(period.end)),
          );
    return Semantics(
      button: true,
      label: [
        _dayName(day),
        if (morning) l10n.hoursMorning else l10n.hoursAfternoon,
        text,
      ].join(l10n.listSeparator),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Corner.badge),
        onTap: () => _edit(day, morning: morning),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            text,
            style: context.type.bodyMedium!.copyWith(
              fontSize: 14.5,
              color: period == null
                  ? context.colors.secondary
                  : context.colors.link,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsForm(
      onSave: () => context.read<PracticeSettingsCubit>().save(
        (saved) => saved.copyWith(hours: _hours),
      ),
      children: [
        DfTable<int>(
          rows: const [1, 2, 3, 4, 5, 6, 7],
          columns: [
            DfColumn(
              label: l10n.hoursDay,
              flex: 3,
              cell: (_, day) => Text(_dayName(day)),
            ),
            DfColumn(
              label: l10n.hoursMorning,
              flex: 4,
              cell: (_, day) => _period(day, morning: true),
            ),
            DfColumn(
              label: l10n.hoursAfternoon,
              flex: 4,
              cell: (_, day) => _period(day, morning: false),
            ),
          ],
        ),
      ],
    );
  }
}

class _PeriodForm extends StatefulWidget {
  const _PeriodForm({
    required this.period,
    required this.other,
    required this.morning,
    required this.isWeekday,
  });

  final OpeningPeriod? period;
  final OpeningPeriod? other;
  final bool morning;
  final bool isWeekday;

  @override
  State<_PeriodForm> createState() => _PeriodFormState();
}

class _PeriodFormState extends State<_PeriodForm> {
  late bool _isOpen = widget.period != null;
  late String _from = OpeningHours.formatMinute(
    widget.period?.start ?? (widget.morning ? 8 * 60 + 30 : 14 * 60),
  );
  late String _to = OpeningHours.formatMinute(
    widget.period?.end ?? (widget.morning ? _noon : 17 * 60 + 30),
  );
  bool _refused = false;

  void _apply({required bool week}) {
    if (!_isOpen) {
      return Navigator.pop(context, (period: null, week: week));
    }
    final (start, end) = (
      OpeningHours.parseMinute(_from),
      OpeningHours.parseMinute(_to),
    );
    final other = widget.other;
    final valid =
        start != null &&
        end != null &&
        start < end &&
        (start < _noon) == widget.morning &&
        (other == null || start >= other.end || end <= other.start);
    if (!valid) return setState(() => _refused = true);
    Navigator.pop(context, (period: OpeningPeriod(start, end), week: week));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget time(String label, String value, ValueChanged<String> onChanged) =>
        DfTextField(
          label: label,
          initialValue: value,
          keyboardType: TextInputType.datetime,
          textDirection: TextDirection.ltr,
          onChanged: onChanged,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        DfSwitch(
          label: l10n.hoursOpen,
          trailing: true,
          value: _isOpen,
          onChanged: (value) => setState(() => _isOpen = value),
        ),
        if (_isOpen)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.md,
            children: [
              Expanded(
                child: time(l10n.hoursFrom, _from, (from) => _from = from),
              ),
              Expanded(child: time(l10n.hoursTo, _to, (to) => _to = to)),
            ],
          ),
        if (_refused)
          DfAlert(
            title: l10n.hoursInvalid,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        DfButton(
          label: l10n.hoursApply,
          size: DfButtonSize.large,
          onPressed: () => _apply(week: false),
        ),
        if (widget.isWeekday)
          DfButton(
            label: l10n.hoursApplyWeek,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: () => _apply(week: true),
          ),
      ],
    );
  }
}
