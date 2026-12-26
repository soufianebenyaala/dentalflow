import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/presentation/cubit/treatments_cubit.dart';
import 'package:dentalflow/features/treatments/presentation/treatment_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _show(BuildContext context, String title, Widget form) {
  final cubit = context.read<TreatmentsCubit>();
  return showDfPanel<void>(
    context,
    title: title,
    dismissible: false,
    builder: (_) => BlocProvider.value(value: cubit, child: form),
  );
}

/// A new treatment of the catalogue, or [service] to change.
Future<void> showServicePanel(BuildContext context, [CareService? service]) =>
    _show(
      context,
      service == null ? context.l10n.newCare : context.l10n.editCare,
      _ServiceForm(service),
    );

/// Adds to [planId], or to the plan in progress of [patientId].
Future<void> showItemPanel(
  BuildContext context, {
  required String patientId,
  String? planId,
  Tooth? tooth,
  Set<ToothSurface> surfaces = const {},
}) => _show(
  context,
  context.l10n.addCare,
  _ItemForm(
    patientId: patientId,
    planId: planId,
    tooth: tooth,
    surfaces: surfaces,
  ),
);

Future<void> showPlanPanel(
  BuildContext context, {
  required String patientId,
  required ValueChanged<String> onCreated,
}) => _show(
  context,
  context.l10n.newPlan,
  _PlanForm(patientId: patientId, onCreated: onCreated),
);

class _WriteError extends StatelessWidget {
  const _WriteError();

  @override
  Widget build(BuildContext context) =>
      context.select((TreatmentsCubit cubit) => cubit.state.writeFailed)
      ? DfAlert(
          title: context.l10n.errorStorage,
          icon: DfIcons.warning,
          tone: DfTone.alert,
        )
      : const SizedBox.shrink();
}

class _PriceField extends StatelessWidget {
  const _PriceField({
    super.key,
    this.initial,
    this.error,
    required this.onChanged,
  });

  final Money? initial;
  final String? error;
  final ValueChanged<String> onChanged;

  /// "120,500", without the unit, so that it can be typed over.
  static String textOf(Money? price) => price == null || price.isZero
      ? ''
      : (price.millimes / 1000).toStringAsFixed(3).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) => DfTextField(
    label: context.l10n.priceInput,
    initialValue: textOf(initial),
    hint: '0,000',
    error: error,
    textDirection: TextDirection.ltr,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: onChanged,
  );
}

class _ServiceForm extends StatefulWidget {
  const _ServiceForm(this.service);

  final CareService? service;

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  static const _durations = [15, 30, 45, 60, 90, 120];
  static const _maxSessions = 10;

  late String _name = widget.service?.name ?? '';
  late String _price = _PriceField.textOf(widget.service?.price);
  late ServiceCategory _category =
      widget.service?.category ?? ServiceCategory.care;
  late int _duration = widget.service?.durationMinutes ?? 30;
  late int _sessions = widget.service?.sessions ?? 1;
  bool _tried = false;

  Money? get _amount =>
      _price.trim().isEmpty ? Money.zero : Money.tryParse(_price);

  Future<void> _save() async {
    final amount = _amount;
    if (_name.trim().isEmpty || amount == null) {
      setState(() => _tried = true);
      return;
    }
    final saved = await context.read<TreatmentsCubit>().saveService(
      CareService(
        id: widget.service?.id ?? '',
        name: _name,
        category: _category,
        durationMinutes: _duration,
        sessions: _sessions,
        price: amount,
      ),
    );
    if (saved && mounted) _leave();
  }

  Future<void> _archive() async {
    final removed = await context.read<TreatmentsCubit>().archiveService(
      widget.service!,
    );
    if (removed && mounted) _leave();
  }

  void _leave() {
    showDfToast(context, context.l10n.careSaved);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        const _WriteError(),
        DfTextField(
          label: l10n.careName,
          isRequired: true,
          initialValue: _name,
          error: _tried && _name.trim().isEmpty ? l10n.fieldRequired : null,
          onChanged: (name) => setState(() => _name = name),
        ),
        DfSelect<ServiceCategory>(
          label: l10n.category,
          value: _category,
          options: {
            for (final category in ServiceCategory.values)
              category: l10n.categoryName(category),
          },
          onChanged: (category) => setState(() => _category = category),
        ),
        _PriceField(
          initial: widget.service?.price,
          error: _tried && _amount == null ? l10n.priceInvalid : null,
          onChanged: (price) => setState(() => _price = price),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.md,
          children: [
            Expanded(
              child: DfSelect<int>(
                label: l10n.duration,
                value: _duration,
                options: {
                  for (final minutes in {
                    ..._durations,
                    _duration,
                  }.toList()..sort())
                    minutes: l10n.durationMinutes(minutes),
                },
                onChanged: (minutes) => setState(() => _duration = minutes),
              ),
            ),
            Expanded(
              child: DfSelect<int>(
                label: l10n.sessionsLabel,
                value: _sessions,
                options: {
                  for (var i = 1; i <= _maxSessions || i <= _sessions; i++)
                    i: '$i',
                },
                onChanged: (count) => setState(() => _sessions = count),
              ),
            ),
          ],
        ),
        DfButton(
          label: widget.service == null ? l10n.addToCatalog : l10n.save,
          size: DfButtonSize.large,
          onPressed: _save,
        ),
        if (widget.service != null)
          DfButton(
            label: l10n.removeFromCatalog,
            kind: DfButtonKind.ghost,
            onPressed: _archive,
          ),
      ],
    );
  }
}

class _ItemForm extends StatefulWidget {
  const _ItemForm({
    required this.patientId,
    required this.surfaces,
    this.planId,
    this.tooth,
  });

  final String patientId;
  final String? planId;
  final Tooth? tooth;
  final Set<ToothSurface> surfaces;

  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> {
  /// The select needs a value for "no tooth".
  static const _wholeMouth = Tooth(0);

  CareService? _service;
  late Tooth _tooth = widget.tooth ?? _wholeMouth;
  String _price = '';
  bool _tried = false;

  Money? get _amount =>
      _price.trim().isEmpty ? Money.zero : Money.tryParse(_price);

  Future<void> _save() async {
    final (service, amount) = (_service, _amount);
    if (service == null || amount == null) {
      setState(() => _tried = true);
      return;
    }
    final l10n = context.l10n;
    final cubit = context.read<TreatmentsCubit>();
    final item = TreatmentItem(
      id: '',
      label: service.name,
      serviceId: service.id,
      tooth: _tooth == _wholeMouth ? null : _tooth,
      surfaces: _tooth == widget.tooth ? widget.surfaces : const {},
      price: amount,
    );
    final added = widget.planId == null
        ? await cubit.addToPatient(
            widget.patientId,
            item,
            title: l10n.treatmentPlan,
          )
        : await cubit.addItem(widget.planId!, item);
    if (!added || !mounted) return;
    showDfToast(context, l10n.careAdded);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final services = context.select(
      (TreatmentsCubit cubit) => cubit.state.services ?? const <CareService>[],
    );
    if (services.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          Text(l10n.emptyCatalog, style: context.type.titleMedium),
          Text(l10n.emptyCatalogBody, style: context.type.bodyMedium),
          const CommonCareButton(),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        const _WriteError(),
        DfSelect<CareService>(
          label: l10n.careLabel,
          value: _service,
          hint: l10n.chooseCare,
          options: {for (final service in services) service: service.name},
          onChanged: (service) => setState(() {
            _service = service;
            _price = _PriceField.textOf(service.price);
          }),
        ),
        if (_tried && _service == null)
          DfAlert(
            title: l10n.chooseCare,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        DfSelect<Tooth>(
          label: l10n.toothLabel,
          value: _tooth,
          options: {
            _wholeMouth: l10n.noTooth,
            for (final dentition in Dentition.values)
              for (final upper in [true, false])
                for (final left in [false, true])
                  for (final tooth in Tooth.row(
                    dentition,
                    upper: upper,
                    left: left,
                  ))
                    tooth: '${tooth.number}',
          },
          onChanged: (tooth) => setState(() => _tooth = tooth),
        ),
        _PriceField(
          // Written again when another treatment is chosen.
          key: ValueKey(_service?.id),
          initial: _service?.price,
          error: _tried && _amount == null ? l10n.priceInvalid : null,
          onChanged: (price) => setState(() => _price = price),
        ),
        DfButton(
          label: l10n.addCare,
          icon: DfIcons.plus,
          size: DfButtonSize.large,
          onPressed: _save,
        ),
      ],
    );
  }
}

class _PlanForm extends StatefulWidget {
  const _PlanForm({required this.patientId, required this.onCreated});

  final String patientId;
  final ValueChanged<String> onCreated;

  @override
  State<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends State<_PlanForm> {
  String _title = '';

  Future<void> _save() async {
    final l10n = context.l10n;
    final id = await context.read<TreatmentsCubit>().createPlan(
      widget.patientId,
      _title.trim().isEmpty ? l10n.treatmentPlan : _title,
    );
    if (id == null || !mounted) return;
    showDfToast(context, l10n.planCreated);
    Navigator.pop(context);
    widget.onCreated(id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        const _WriteError(),
        DfTextField(
          label: l10n.planName,
          hint: l10n.planNameHint,
          help: l10n.optional,
          autofocus: true,
          onChanged: (title) => _title = title,
          onSubmitted: _save,
        ),
        DfButton(
          label: l10n.createPlan,
          size: DfButtonSize.large,
          onPressed: _save,
        ),
      ],
    );
  }
}

/// Fills an empty catalogue with common treatments, without prices.
class CommonCareButton extends StatefulWidget {
  const CommonCareButton({super.key});

  @override
  State<CommonCareButton> createState() => _CommonCareButtonState();
}

class _CommonCareButtonState extends State<CommonCareButton> {
  bool _busy = false;

  Future<void> _add() async {
    setState(() => _busy = true);
    final common = context.l10n.commonCare;
    final cubit = context.read<TreatmentsCubit>();
    for (final (name, category, minutes, sessions) in common) {
      final saved = await cubit.saveService(
        CareService(
          id: '',
          name: name,
          category: category,
          durationMinutes: minutes,
          sessions: sessions,
        ),
      );
      if (!saved) break;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => DfButton(
    label: context.l10n.useCommonCare,
    icon: DfIcons.plus,
    busy: _busy,
    onPressed: _add,
  );
}
