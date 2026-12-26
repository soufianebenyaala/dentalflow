import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/validators.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:dentalflow/features/settings/domain/practice_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/practice_settings_cubit.dart';
import 'package:dentalflow/features/settings/presentation/widgets/settings_form.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Name, contact and address, as printed on documents.
class PracticeForm extends StatefulWidget {
  const PracticeForm(this.saved, {super.key});

  final PracticeSettings saved;

  @override
  State<PracticeForm> createState() => _PracticeFormState();
}

class _PracticeFormState extends State<PracticeForm> {
  late PracticeSettings _draft = widget.saved;
  bool _tried = false;

  Future<bool?> _save() async {
    final valid = Validators.notBlank(_draft.name);
    setState(() => _tried = !valid);
    if (!valid) return null;
    return context.read<PracticeSettingsCubit>().save(
      (saved) => saved.copyWith(
        name: _draft.name,
        phone: _draft.phone,
        taxId: _draft.taxId,
        address: _draft.address,
        region: _draft.region,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final region = _draft.region;
    return SettingsForm(
      onSave: _save,
      children: [
        DfTextField(
          label: l10n.practiceName,
          initialValue: _draft.name,
          isRequired: true,
          error: _tried ? l10n.settingsNameRequired : null,
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
          onChanged: (name) => _draft = _draft.copyWith(name: name),
        ),
        FieldPair(
          DfTextField(
            label: l10n.practicePhone,
            initialValue: _draft.phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            onChanged: (phone) => _draft = _draft.copyWith(phone: phone),
          ),
          DfTextField(
            label: l10n.taxId,
            initialValue: _draft.taxId,
            textDirection: TextDirection.ltr,
            onChanged: (taxId) => _draft = _draft.copyWith(taxId: taxId),
          ),
        ),
        DfTextField(
          label: l10n.address,
          initialValue: _draft.address,
          onChanged: (address) => _draft = _draft.copyWith(address: address),
        ),
        DfSelect<String>(
          label: l10n.region,
          value: region.isEmpty ? null : region,
          options: {
            for (final name in {
              ...PracticeDraft.regions,
              if (region.isNotEmpty) region,
            })
              name: name,
          },
          onChanged: (region) =>
              setState(() => _draft = _draft.copyWith(region: region)),
        ),
      ],
    );
  }
}

/// How the person appears to the team and on documents.
class ProfileForm extends StatefulWidget {
  const ProfileForm(this.saved, {super.key});

  final OwnProfile saved;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  late OwnProfile _draft = widget.saved;
  bool _tried = false;

  Future<bool?> _save() async {
    final valid = Validators.notBlank(_draft.name);
    setState(() => _tried = !valid);
    if (!valid) return null;
    return context.read<PracticeSettingsCubit>().saveProfile(_draft);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsForm(
      onSave: _save,
      children: [
        DfTextField(
          label: l10n.displayName,
          initialValue: _draft.name,
          isRequired: true,
          error: _tried ? l10n.settingsNameRequired : null,
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
          onChanged: (name) => _draft = _draft.copyWith(name: name),
        ),
        if (_draft.isDentist) ...[
          DfTextField(
            label: l10n.licenseNumber,
            initialValue: _draft.licenseNumber,
            textDirection: TextDirection.ltr,
            onChanged: (number) =>
                _draft = _draft.copyWith(licenseNumber: number),
          ),
          DfSelect<String>(
            label: l10n.specialty,
            value: _draft.specialty,
            options: {
              for (final code in PracticeDraft.specialties)
                code: l10n.specialtyName(code),
            },
            onChanged: (code) =>
                setState(() => _draft = _draft.copyWith(specialty: code)),
          ),
        ],
      ],
    );
  }
}

/// What the calendar proposes for a new appointment.
class AppointmentsForm extends StatefulWidget {
  const AppointmentsForm(this.saved, {super.key});

  final PracticeSettings saved;

  @override
  State<AppointmentsForm> createState() => _AppointmentsFormState();
}

class _AppointmentsFormState extends State<AppointmentsForm> {
  late int _length = widget.saved.appointmentMinutes;
  late int _step = widget.saved.stepMinutes;

  /// The choices of the design, and the saved value when it is another one.
  Widget _minutes(
    String label,
    List<int> choices,
    int value,
    ValueChanged<int> onChanged,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.sm,
    children: [
      Text(label, style: context.type.labelMedium),
      DfSegments<int>(
        value: value,
        options: {
          for (final minutes in {...choices, value}.toList()..sort())
            minutes: context.l10n.settingsMinutes(minutes),
        },
        onChanged: (minutes) => setState(() => onChanged(minutes)),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsForm(
      onSave: () => context.read<PracticeSettingsCubit>().save(
        (saved) =>
            saved.copyWith(appointmentMinutes: _length, stepMinutes: _step),
      ),
      children: [
        _minutes(
          l10n.settingsDuration,
          PracticeSettings.durations,
          _length,
          (minutes) => _length = minutes,
        ),
        _minutes(
          l10n.settingsStep,
          PracticeSettings.steps,
          _step,
          (minutes) => _step = minutes,
        ),
      ],
    );
  }
}

class BillingForm extends StatefulWidget {
  const BillingForm(this.saved, {super.key});

  final PracticeSettings saved;

  @override
  State<BillingForm> createState() => _BillingFormState();
}

class _BillingFormState extends State<BillingForm> {
  late String _rate = _rateText(widget.saved.vatRateBp);
  late String _invoices = widget.saved.invoicePrefix;
  late String _receipts = widget.saved.receiptPrefix;
  late String _footer = widget.saved.invoiceFooter;
  bool _tried = false;

  static String _rateText(int basisPoints) => (basisPoints / 100)
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'\.?0+$'), '')
      .replaceFirst('.', ',');

  Future<bool?> _save() async {
    final rate = PracticeRules.parseRate(_rate);
    final valid =
        rate != null &&
        PracticeRules.prefix(_invoices) &&
        PracticeRules.prefix(_receipts);
    setState(() => _tried = !valid);
    if (!valid) return null;
    return context.read<PracticeSettingsCubit>().save(
      (saved) => saved.copyWith(
        vatRateBp: rate,
        invoicePrefix: _invoices,
        receiptPrefix: _receipts,
        invoiceFooter: _footer,
      ),
    );
  }

  Widget _prefix(String label, String value, ValueChanged<String> onChanged) =>
      DfTextField(
        label: label,
        initialValue: value,
        textDirection: TextDirection.ltr,
        help: context.l10n.settingsPrefixHelp,
        error: _tried && !PracticeRules.prefix(value)
            ? context.l10n.settingsPrefixInvalid
            : null,
        inputFormatters: [
          _UpperCase(),
          FilteringTextInputFormatter.allow(RegExp('[A-Z0-9]')),
          LengthLimitingTextInputFormatter(8),
        ],
        onChanged: onChanged,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsForm(
      onSave: _save,
      children: [
        DfTextField(
          label: l10n.settingsVat,
          initialValue: _rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          error: _tried && PracticeRules.parseRate(_rate) == null
              ? l10n.settingsVatInvalid
              : null,
          onChanged: (rate) => _rate = rate,
        ),
        FieldPair(
          _prefix(
            l10n.settingsInvoicePrefix,
            _invoices,
            (prefix) => _invoices = prefix,
          ),
          _prefix(
            l10n.settingsReceiptPrefix,
            _receipts,
            (prefix) => _receipts = prefix,
          ),
        ),
        DfTextField(
          label: l10n.settingsFooter,
          initialValue: _footer,
          lines: 3,
          inputFormatters: [LengthLimitingTextInputFormatter(500)],
          onChanged: (footer) => _footer = footer,
        ),
      ],
    );
  }
}

class _UpperCase extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}
