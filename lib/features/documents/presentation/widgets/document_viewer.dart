import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:dentalflow/features/documents/presentation/cubit/document_content_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The document on black, with what can be done with it. Needs a
/// [DocumentContentCubit].
class DocumentViewer extends StatefulWidget {
  const DocumentViewer({
    super.key,
    required this.document,
    required this.output,
    this.onNotes,
  });

  final PatientDocument document;
  final DocumentOutput output;

  /// Null where the notes are shown beside.
  final VoidCallback? onNotes;

  @override
  State<DocumentViewer> createState() => _DocumentViewerState();
}

class _DocumentViewerState extends State<DocumentViewer> {
  static const _zoom = 2.0;
  static const _maxZoom = 8.0;

  /// Turns white into black and back.
  static const _inverted = ColorFilter.matrix([
    ...[-1, 0, 0, 0, 255],
    ...[0, -1, 0, 0, 255],
    ...[0, 0, -1, 0, 255],
    ...[0, 0, 0, 1, 0],
  ]);

  final _transformation = TransformationController();
  bool _isInverted = false;
  Size _area = Size.zero;

  bool get _isPdf => widget.document.kind == DocumentKind.pdf;

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  /// Around the middle of what is shown.
  void _toggleZoom() {
    if (_transformation.value.getMaxScaleOnAxis() > 1.01) {
      _transformation.value = Matrix4.identity();
      return;
    }
    _transformation.value = Matrix4.identity()
      ..translateByDouble(
        -_area.width * (_zoom - 1) / 2,
        -_area.height * (_zoom - 1) / 2,
        0,
        1,
      )
      ..scaleByDouble(_zoom, _zoom, 1, 1);
  }

  /// A name every system accepts.
  String get _fileName {
    final name = widget.document.title
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
        .trim();
    return name.isEmpty ? 'document' : name;
  }

  Future<void> _export(Uint8List bytes) async {
    final l10n = context.l10n;
    final format = FileFormat.of(bytes) ?? FileFormat.jpeg;
    final extension = switch (format) {
      FileFormat.jpeg => 'jpg',
      FileFormat.png => 'png',
      FileFormat.pdf => 'pdf',
    };
    final worked = await widget.output.shareFile(
      bytes,
      '$_fileName.$extension',
      format.mimeType,
    );
    if (!worked && mounted) showDfToast(context, l10n.exportFailed);
  }

  Future<void> _print(Uint8List bytes) async {
    final l10n = context.l10n;
    final worked = _isPdf
        ? await widget.output.printPdf(bytes, _fileName)
        : await widget.output.printImage(bytes, _fileName);
    if (!worked && mounted) showDfToast(context, l10n.printFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final content = context.watch<DocumentContentCubit>().state;
    final bytes = content is ContentReady ? content.bytes : null;
    return ColoredBox(
      color: OnBlack.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRect(
              child: switch (content) {
                ContentLoading() => const Center(
                  child: CircularProgressIndicator(color: OnBlack.text),
                ),
                ContentFailed(:final needsNetwork) => _Message(
                  title: l10n.documentOpenFailed,
                  body: widget.document.place == FilePlace.elsewhere
                      ? l10n.onAnotherDeviceBody
                      : needsNetwork
                      ? l10n.documentNeedsNetwork
                      : null,
                  onRetry: context.read<DocumentContentCubit>().load,
                ),
                ContentReady(:final bytes) => LayoutBuilder(
                  builder: (_, constraints) {
                    _area = constraints.biggest;
                    return _content(bytes);
                  },
                ),
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.sm),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                if (!_isPdf) ...[
                  ValueListenableBuilder(
                    valueListenable: _transformation,
                    builder: (_, value, _) => _Action(
                      icon: DfIcons.search,
                      label: value.getMaxScaleOnAxis() > 1.01
                          ? l10n.zoomOut
                          : l10n.zoomIn,
                      onPressed: bytes == null ? null : _toggleZoom,
                    ),
                  ),
                  _Action(
                    icon: DfIcons.eye,
                    label: l10n.invert,
                    selected: _isInverted,
                    onPressed: bytes == null
                        ? null
                        : () => setState(() => _isInverted = !_isInverted),
                  ),
                ],
                if (widget.onNotes case final onNotes?)
                  _Action(
                    icon: DfIcons.edit,
                    label: l10n.edit,
                    onPressed: onNotes,
                  ),
                _Action(
                  icon: DfIcons.download,
                  label: l10n.exportFile,
                  onPressed: bytes == null ? null : () => _export(bytes),
                ),
                _Action(
                  icon: DfIcons.printer,
                  label: l10n.print,
                  onPressed: bytes == null ? null : () => _print(bytes),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(Uint8List bytes) {
    if (_isPdf) return _PdfPages(bytes, widget.output);
    final image = Image.memory(
      bytes,
      fit: BoxFit.contain,
      semanticLabel: widget.document.title,
      errorBuilder: (context, _, _) =>
          _Message(title: context.l10n.documentOpenFailed),
    );
    return InteractiveViewer(
      transformationController: _transformation,
      maxScale: _maxZoom,
      child: SizedBox.fromSize(
        size: _area,
        child: _isInverted
            ? ColorFiltered(colorFilter: _inverted, child: image)
            : image,
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, this.body, this.onRetry});

  final String title;
  final String? body;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Space.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.md,
        children: [
          const DfIcon(DfIcons.cloudOff, size: 30, color: OnBlack.secondary),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.type.titleSmall!.copyWith(color: OnBlack.text),
          ),
          if (body case final body?)
            Text(
              body,
              textAlign: TextAlign.center,
              style: context.type.bodySmall!.copyWith(color: OnBlack.secondary),
            ),
          if (onRetry case final onRetry?)
            DfButton(
              label: context.l10n.retry,
              kind: DfButtonKind.secondary,
              onPressed: onRetry,
            ),
        ],
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
  });

  final DfIcons icon;
  final String label;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor: selected ? OnNavy.selected : OnBlack.control,
        disabledBackgroundColor: OnBlack.control,
        foregroundColor: OnBlack.text,
        disabledForegroundColor: OnBlack.secondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.control),
        ),
      ),
      icon: DfIcon(
        icon,
        size: 17,
        color: onPressed == null ? OnBlack.secondary : OnBlack.text,
      ),
      label: Text(label),
    ),
  );
}

/// The pages appear one after the other while they are drawn.
class _PdfPages extends StatefulWidget {
  const _PdfPages(this.bytes, this.output);

  final Uint8List bytes;
  final DocumentOutput output;

  @override
  State<_PdfPages> createState() => _PdfPagesState();
}

class _PdfPagesState extends State<_PdfPages> {
  final _pages = <Uint8List>[];
  late StreamSubscription<Uint8List> _subscription;
  bool _isDone = false;

  @override
  void initState() {
    super.initState();
    _draw();
  }

  @override
  void didUpdateWidget(_PdfPages before) {
    super.didUpdateWidget(before);
    if (identical(before.bytes, widget.bytes)) return;
    unawaited(_subscription.cancel());
    _pages.clear();
    _isDone = false;
    _draw();
  }

  void _draw() => _subscription = widget.output
      .pagesOf(widget.bytes)
      .listen(
        (page) => setState(() => _pages.add(page)),
        onError: (_) => setState(() => _isDone = true),
        onDone: () => setState(() => _isDone = true),
        cancelOnError: true,
      );

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_pages.isEmpty) {
      return _isDone
          ? _Message(title: context.l10n.documentOpenFailed)
          : const Center(child: CircularProgressIndicator(color: OnBlack.text));
    }
    return InteractiveViewer(
      maxScale: 4,
      child: ListView.separated(
        padding: const EdgeInsets.all(Space.md),
        itemCount: _pages.length,
        separatorBuilder: (_, _) => const SizedBox(height: Space.md),
        itemBuilder: (context, index) => Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(MediaQuery.sizeOf(context).width, 820),
            ),
            child: Image.memory(
              _pages[index],
              gaplessPlayback: true,
              semanticLabel: context.l10n.pageOf(index + 1, _pages.length),
            ),
          ),
        ),
      ),
    );
  }
}
