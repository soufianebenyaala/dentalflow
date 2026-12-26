import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/documents/file_source.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:dentalflow/features/documents/presentation/cubit/document_content_cubit.dart';
import 'package:dentalflow/features/documents/presentation/cubit/documents_cubit.dart';
import 'package:dentalflow/features/documents/presentation/document_labels.dart';
import 'package:dentalflow/features/documents/presentation/widgets/document_grid.dart';
import 'package:dentalflow/features/documents/presentation/widgets/document_panels.dart';
import 'package:dentalflow/features/documents/presentation/widgets/document_viewer.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The documents of a patient. A wide window shows one beside the others, and
/// a narrow one gives it the whole page.
class DocumentsPage extends StatelessWidget {
  const DocumentsPage({
    super.key,
    required this.patientId,
    required this.documents,
    required this.output,
    required this.source,
    this.documentId,
  });

  static const _wide = 980.0;

  final String patientId;
  final String? documentId;
  final DocumentRepository documents;
  final DocumentOutput output;
  final FileSource source;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= _wide;
      return documentId != null && !wide
          ? BackTo(
              () => context.go(Routes.documentsOf(patientId)),
              child: _single(context),
            )
          : _list(context, wide: wide);
    },
  );

  void _open(BuildContext context, PatientDocument document) =>
      context.go(Routes.document(patientId, document.id));

  Widget _list(BuildContext context, {required bool wide}) {
    final l10n = context.l10n;
    final state = context.watch<DocumentsCubit>().state;
    final selected = state.find(documentId) ?? state.shown.firstOrNull;
    final grid = DocumentGrid(
      documents: documents,
      selectedId: wide ? selected?.id : null,
      onOpen: (document) => _open(context, document),
    );
    void add() => showAddDocument(context, source);
    return DfPage(
      title: l10n.navDocuments,
      subtitle: state.patientName,
      scrollable: false,
      parent: (
        label: l10n.navDocuments,
        current: state.patientName,
        onOpen: () => context.go(Routes.documents),
      ),
      actions: [
        if (Breakpoint.isDesktop(context))
          DfButton(
            label: l10n.addDocument,
            icon: DfIcons.upload,
            onPressed: add,
          )
        else
          DfIconButton(
            icon: DfIcons.upload,
            label: l10n.addDocument,
            filled: true,
            onPressed: add,
          ),
      ],
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.lg,
              children: [
                SizedBox(width: 196, child: _Filters(state)),
                Expanded(flex: 4, child: grid),
                if (selected != null)
                  Expanded(
                    flex: 5,
                    child: _Preview(
                      key: ValueKey(selected.id),
                      document: selected,
                      documents: documents,
                      output: output,
                      onRemoved: () =>
                          context.go(Routes.documentsOf(patientId)),
                    ),
                  ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.lg,
              children: [
                _KindChips(state.kind),
                Expanded(child: grid),
              ],
            ),
    );
  }

  Widget _single(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<DocumentsCubit>().state;
    final document = state.find(documentId);
    void back() => context.go(Routes.documentsOf(patientId));
    if (document == null) {
      return DfPage(
        title: l10n.navDocuments,
        parent: (
          label: l10n.navDocuments,
          current: state.patientName,
          onOpen: back,
        ),
        child: state.all == null && !state.failed
            ? const SizedBox.shrink()
            : DfMessageState(
                icon: DfIcons.search,
                title: l10n.documentMissing,
                body: l10n.documentMissingBody,
              ),
      );
    }
    return ColoredBox(
      color: OnBlack.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.sm,
              ),
              child: Row(
                spacing: Space.sm,
                children: [
                  DfIconButton(
                    icon: DfIcons.chevronLeft,
                    label: l10n.back,
                    color: OnBlack.text,
                    onPressed: back,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          document.title,
                          style: context.type.titleMedium!.copyWith(
                            color: OnBlack.text,
                          ),
                        ),
                        Text(
                          [
                            document.patientName,
                            if (document.day case final day?)
                              Dates.long(day, l10n.localeName),
                          ].join(l10n.listSeparator),
                          style: context.type.bodySmall!.copyWith(
                            color: OnBlack.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  DfIconButton(
                    icon: DfIcons.trash,
                    label: l10n.removeDocument,
                    color: OnBlack.text,
                    onPressed: () =>
                        showRemoveDocument(context, document, onRemoved: back),
                  ),
                ],
              ),
            ),
            Expanded(
              child: BlocProvider(
                key: ValueKey(document.id),
                create: (_) => DocumentContentCubit(documents, document.id),
                child: DocumentViewer(
                  document: document,
                  output: output,
                  onNotes: () => showEditDocument(context, document),
                ),
              ),
            ),
            if (document.caption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: Space.md,
                ),
                child: Text(
                  document.caption,
                  style: context.type.bodyMedium!.copyWith(color: OnBlack.text),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The documents in the record of a patient.
class PatientDocuments extends StatelessWidget {
  const PatientDocuments({
    super.key,
    required this.patientId,
    required this.documents,
    required this.source,
  });

  final String patientId;
  final DocumentRepository documents;
  final FileSource source;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.lg,
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: DfButton(
          label: context.l10n.addDocument,
          icon: DfIcons.upload,
          onPressed: () => showAddDocument(context, source),
        ),
      ),
      DocumentGrid(
        documents: documents,
        shrinkWrap: true,
        onOpen: (document) =>
            context.go(Routes.document(patientId, document.id)),
      ),
    ],
  );
}

String _filterLabel(AppLocalizations l10n, DocumentKind? kind) =>
    switch (kind) {
      null => l10n.filterAll,
      DocumentKind.xray => l10n.filterXrays,
      DocumentKind.photo => l10n.filterPhotos,
      DocumentKind.pdf => l10n.kindPdf,
    };

class _KindChips extends StatelessWidget {
  const _KindChips(this.kind);

  final DocumentKind? kind;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      spacing: Space.sm,
      children: [
        for (final option in [null, ...DocumentKind.values])
          DfChip(
            label: _filterLabel(context.l10n, option),
            selected: option == kind,
            exclusive: true,
            onTap: () => context.read<DocumentsCubit>().show(option),
          ),
      ],
    ),
  );
}

class _Filters extends StatelessWidget {
  const _Filters(this.state);

  final DocumentsState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final all = state.all ?? const [];
    final here = all.where((document) => document.isOnDevice).length;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          for (final kind in [null, ...DocumentKind.values])
            Semantics(
              selected: kind == state.kind,
              button: true,
              child: Material(
                color: kind == state.kind ? c.surface : c.page,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Corner.control),
                  side: kind == state.kind
                      ? BorderSide(color: c.line)
                      : BorderSide.none,
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Corner.control),
                  onTap: () => context.read<DocumentsCubit>().show(kind),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: Space.md),
                    child: Row(
                      spacing: 10,
                      children: [
                        DfIcon(iconOfKind(kind), size: 17),
                        Expanded(
                          child: Text(
                            _filterLabel(l10n, kind),
                            style: context.type.labelLarge,
                          ),
                        ),
                        Text(
                          '${state.countOf(kind)}',
                          style: context.type.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (all.isNotEmpty)
            DfCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Space.sm,
                children: [
                  Text(l10n.onDevice, style: context.type.bodySmall),
                  Text(
                    l10n.filesOnDevice(here, all.length),
                    style: context.type.titleSmall,
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: here / all.length,
                      minHeight: 6,
                      color: c.accent,
                      backgroundColor: c.quiet,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    super.key,
    required this.document,
    required this.documents,
    required this.output,
    required this.onRemoved,
  });

  final PatientDocument document;
  final DocumentRepository documents;
  final DocumentOutput output;
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final details = [
      (l10n.documentPatient, document.patientName),
      if (document.addedBy case final name?) (l10n.documentAddedBy, name),
      (
        l10n.onDevice,
        document.isOnDevice
            ? l10n.offlineAvailable
            : l10n.placeOf(document.place).label,
      ),
    ];
    return LayoutBuilder(
      builder: (_, constraints) => ListView(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(Corner.card),
            child: SizedBox(
              height: (constraints.maxHeight * 0.6).clamp(260, 640),
              child: BlocProvider(
                create: (_) => DocumentContentCubit(documents, document.id),
                child: DocumentViewer(document: document, output: output),
              ),
            ),
          ),
          const SizedBox(height: Space.md),
          DfCard(
            padding: const EdgeInsets.all(Space.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.md,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        document.title,
                        style: context.type.titleMedium,
                      ),
                    ),
                    DfIconButton(
                      icon: DfIcons.edit,
                      label: l10n.editDocument,
                      onPressed: () => showEditDocument(context, document),
                    ),
                    DfIconButton(
                      icon: DfIcons.trash,
                      label: l10n.removeDocument,
                      onPressed: () => showRemoveDocument(
                        context,
                        document,
                        onRemoved: onRemoved,
                      ),
                    ),
                  ],
                ),
                Text(
                  l10n.documentSummary(document),
                  style: context.type.bodySmall,
                ),
                for (final (label, value) in details)
                  Row(
                    spacing: Space.md,
                    children: [
                      Text(label, style: context.type.bodySmall),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: context.type.titleSmall,
                        ),
                      ),
                    ],
                  ),
                if (document.caption.isNotEmpty)
                  Text(document.caption, style: context.type.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
