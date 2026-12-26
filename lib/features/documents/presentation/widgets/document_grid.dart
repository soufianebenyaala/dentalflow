import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:dentalflow/features/documents/presentation/cubit/document_content_cubit.dart';
import 'package:dentalflow/features/documents/presentation/cubit/documents_cubit.dart';
import 'package:dentalflow/features/documents/presentation/document_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The documents as cards. Give [shrinkWrap] when the page scrolls by itself.
class DocumentGrid extends StatelessWidget {
  const DocumentGrid({
    super.key,
    required this.documents,
    required this.onOpen,
    this.selectedId,
    this.shrinkWrap = false,
  });

  final DocumentRepository documents;
  final ValueChanged<PatientDocument> onOpen;
  final String? selectedId;
  final bool shrinkWrap;

  static const _pictureHeight = 122.0;
  static const _textHeight = 98.0;
  static const _padding = 26.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<DocumentsCubit>().state;
    if (state.failed) {
      return DfAlert(
        title: l10n.documentsLoadFailed,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      );
    }
    if (state.all == null) return DfListSkeleton(label: l10n.openingData);
    final shown = state.shown;
    if (shown.isEmpty) {
      return DfMessageState(
        icon: DfIcons.image,
        title: l10n.noDocument,
        body: l10n.noDocumentBody,
      );
    }
    return GridView.builder(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: EdgeInsets.zero,
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: Space.md,
        crossAxisSpacing: Space.md,
        mainAxisExtent:
            _pictureHeight +
            _padding +
            MediaQuery.textScalerOf(context).scale(_textHeight),
      ),
      itemCount: shown.length,
      itemBuilder: (_, index) => _DocumentCard(
        key: ValueKey(shown[index].id),
        document: shown[index],
        documents: documents,
        selected: shown[index].id == selectedId,
        onTap: () => onOpen(shown[index]),
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    super.key,
    required this.document,
    required this.documents,
    required this.selected,
    required this.onTap,
  });

  final PatientDocument document;
  final DocumentRepository documents;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final place = l10n.placeOf(document.place);
    final (_, foreground) = toneColors(c, place.tone);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.card),
          side: selected
              ? BorderSide(color: c.accent, width: 2)
              : BorderSide(color: c.line),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: DocumentGrid._pictureHeight,
                child: _Thumbnail(document, documents),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(Space.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        document.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.titleSmall,
                      ),
                      Text(
                        l10n.documentSummary(document),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodySmall,
                      ),
                      Row(
                        spacing: 6,
                        children: [
                          DfIcon(place.icon, size: 14, color: foreground),
                          Flexible(
                            child: Text(
                              place.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.labelSmall!.copyWith(
                                color: foreground,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The picture when it is on this device, otherwise the icon of its kind: a
/// list must not download every file.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.document, this.documents);

  final PatientDocument document;
  final DocumentRepository documents;

  @override
  Widget build(BuildContext context) {
    final icon = ColoredBox(
      color: context.colors.quiet,
      child: Center(child: DfIcon(iconOfKind(document.kind), size: 30)),
    );
    if (document.kind == DocumentKind.pdf || !document.isOnDevice) return icon;
    return BlocProvider(
      create: (_) => DocumentContentCubit(documents, document.id),
      child: BlocBuilder<DocumentContentCubit, DocumentContent>(
        builder: (context, content) => switch (content) {
          ContentReady(:final bytes) => ColoredBox(
            color: OnBlack.background,
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              // Never the full size of an X-ray in memory for a thumbnail.
              cacheWidth: (220 * MediaQuery.devicePixelRatioOf(context))
                  .round(),
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => icon,
            ),
          ),
          _ => icon,
        },
      ),
    );
  }
}
