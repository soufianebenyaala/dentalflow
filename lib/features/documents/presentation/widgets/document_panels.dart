import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/file_source.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:dentalflow/features/documents/presentation/cubit/documents_cubit.dart';
import 'package:dentalflow/features/documents/presentation/document_labels.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showAddDocument(BuildContext context, FileSource source) {
  final cubit = context.read<DocumentsCubit>();
  return showDfPanel<void>(
    context,
    title: context.l10n.addDocument,
    dismissible: false,
    builder: (_) => BlocProvider.value(value: cubit, child: _AddForm(source)),
  );
}

Future<void> showEditDocument(BuildContext context, PatientDocument document) {
  final cubit = context.read<DocumentsCubit>();
  return showDfPanel<void>(
    context,
    title: context.l10n.editDocument,
    dismissible: false,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: _EditForm(document)),
  );
}

Future<void> showRemoveDocument(
  BuildContext context,
  PatientDocument document, {
  required VoidCallback onRemoved,
}) {
  final cubit = context.read<DocumentsCubit>();
  final l10n = context.l10n;
  return showDfPanel<void>(
    context,
    title: l10n.removeDocumentTitle,
    builder: (panel) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Text(l10n.removeDocumentBody, style: context.type.bodyMedium),
        DfButton(
          label: l10n.removeDocument,
          icon: DfIcons.trash,
          size: DfButtonSize.large,
          kind: DfButtonKind.destructive,
          onPressed: () async {
            Navigator.pop(panel);
            final removed = await cubit.remove(document.id);
            if (!context.mounted) return;
            showDfToast(
              context,
              removed ? l10n.documentRemoved : l10n.errorStorage,
            );
            if (removed) onRemoved();
          },
        ),
        DfButton(
          label: l10n.keepDocument,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.large,
          onPressed: () => Navigator.pop(panel),
        ),
      ],
    ),
  );
}

/// First the file, then what it is.
class _AddForm extends StatefulWidget {
  const _AddForm(this.source);

  final FileSource source;

  @override
  State<_AddForm> createState() => _AddFormState();
}

class _AddFormState extends State<_AddForm> {
  final _title = TextEditingController();
  SourceFile? _file;
  FileFormat? _format;
  DocumentKind _kind = DocumentKind.xray;
  late DateTime _day = context.read<DocumentsCubit>().today;
  String? _problem;
  bool _isBusy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _choose(
    Future<SourceFile?> Function() pick, {
    required DocumentKind kind,
  }) async {
    if (_isBusy) return;
    final l10n = context.l10n;
    setState(() {
      _isBusy = true;
      _problem = null;
    });
    SourceFile? file;
    String? problem;
    try {
      file = await pick();
    } catch (_) {
      // Each system reports a refused camera or a lost file its own way.
      problem = l10n.fileUnreadable;
    }
    if (!mounted) return;
    final format = file == null ? null : FileFormat.of(file.bytes);
    if (file != null) {
      if (file.bytes.length > FileFormat.maxBytes) {
        problem = l10n.fileTooLarge;
      } else if (format == null) {
        problem = l10n.fileUnsupported;
      }
    }
    setState(() {
      _isBusy = false;
      _problem = problem;
      if (problem != null || file == null) return;
      _file = file;
      _format = format;
      _kind = format == FileFormat.pdf ? DocumentKind.pdf : kind;
    });
  }

  Future<void> _save() async {
    if (_isBusy) return;
    final l10n = context.l10n;
    final title = _title.text.trim();
    setState(() => _isBusy = true);
    final saved = await context.read<DocumentsCubit>().add(
      _file!,
      _format!,
      kind: _kind,
      title: title.isEmpty ? l10n.kindLabel(_kind) : title,
      day: _day,
    );
    if (!mounted) return;
    if (!saved) {
      setState(() => _isBusy = false);
      return;
    }
    showDfToast(context, l10n.documentAdded);
    Navigator.pop(context);
  }

  Future<void> _chooseDay() async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(1950),
      lastDate: context.read<DocumentsCubit>().today,
    );
    if (chosen == null || !mounted) return;
    setState(() => _day = DateTime.utc(chosen.year, chosen.month, chosen.day));
  }

  @override
  Widget build(BuildContext context) =>
      _file == null ? _sources(context) : _details(context);

  Widget _sources(BuildContext context) {
    final l10n = context.l10n;
    final source = widget.source;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_problem case final problem?)
          DfAlert(title: problem, icon: DfIcons.warning, tone: DfTone.alert),
        if (source.hasCamera) ...[
          DfListRow(
            icon: DfIcons.camera,
            title: l10n.takePhoto,
            subtitle: l10n.takePhotoHint,
            onTap: () => _choose(source.takePhoto, kind: DocumentKind.photo),
          ),
          DfListRow(
            icon: DfIcons.image,
            title: l10n.chooseFromGallery,
            subtitle: l10n.chooseFromGalleryHint,
            onTap: () => _choose(source.chooseImage, kind: DocumentKind.photo),
          ),
        ],
        DfListRow(
          icon: DfIcons.upload,
          title: l10n.importFile,
          subtitle: l10n.importFileHint,
          last: true,
          onTap: () => _choose(source.chooseFile, kind: DocumentKind.xray),
        ),
      ],
    );
  }

  Widget _details(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (context.select((DocumentsCubit cubit) => cubit.state.writeFailed))
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        Text(
          [
            _file!.name,
            l10n.fileSize(_file!.bytes.length),
          ].join(l10n.listSeparator),
          style: context.type.bodySmall,
        ),
        if (_format != FileFormat.pdf)
          DfChips<DocumentKind>(
            label: l10n.documentKind,
            value: _kind,
            options: {
              for (final kind in [DocumentKind.xray, DocumentKind.photo])
                kind: l10n.kindLabel(kind),
            },
            onChanged: (kind) => setState(() => _kind = kind),
          ),
        DfTextField(
          label: l10n.documentTitle,
          controller: _title,
          hint: l10n.documentTitleHint,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(l10n.documentDay, style: context.type.labelMedium),
            InkWell(
              borderRadius: BorderRadius.circular(Corner.control),
              onTap: _chooseDay,
              child: InputDecorator(
                decoration: const InputDecoration(),
                child: Text(
                  Dates.long(_day, l10n.localeName),
                  style: context.type.bodyMedium,
                ),
              ),
            ),
          ],
        ),
        Text(l10n.availableAtOnce, style: context.type.bodySmall),
        DfButton(
          label: l10n.save,
          size: DfButtonSize.large,
          onPressed: _isBusy ? null : _save,
        ),
      ],
    );
  }
}

class _EditForm extends StatefulWidget {
  const _EditForm(this.document);

  final PatientDocument document;

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  late final _title = TextEditingController(text: widget.document.title);
  late final _caption = TextEditingController(text: widget.document.caption);
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _caption.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = l10n.fieldRequired);
      return;
    }
    final saved = await context.read<DocumentsCubit>().edit(
      widget.document.id,
      title: _title.text,
      caption: _caption.text,
    );
    if (!mounted || !saved) return;
    showDfToast(context, l10n.documentSaved);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (context.select((DocumentsCubit cubit) => cubit.state.writeFailed))
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        DfTextField(
          label: l10n.documentTitle,
          controller: _title,
          error: _error,
          isRequired: true,
        ),
        DfTextField(
          label: l10n.documentCaption,
          controller: _caption,
          lines: 4,
        ),
        DfButton(label: l10n.save, size: DfButtonSize.large, onPressed: _save),
      ],
    );
  }
}
