import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Frame of the pages shown before the application: brand panel beside the
/// form on desktop, back and logo above it on mobile.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.children,
    this.body,
    this.header,
    this.footer,
    this.onBack,
  });

  final String title;
  final String? body;

  /// Above the title, for the steps of the setup.
  final Widget? header;
  final List<Widget> children;

  /// Kept at the bottom of the screen on mobile.
  final Widget? footer;
  final VoidCallback? onBack;

  /// The back gesture does the same as the back button.
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: onBack == null,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) onBack?.call();
    },
    child: _content(context),
  );

  Widget _content(BuildContext context) {
    final desktop = Breakpoint.isDesktop(context);
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.sm,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: desktop
                ? context.type.displaySmall
                : context.type.headlineLarge,
          ),
        ),
        if (body != null) Text(body!, style: context.type.bodyLarge),
      ],
    );
    final back = onBack == null
        ? null
        : DfIconButton(
            icon: DfIcons.chevronLeft,
            label: context.l10n.back,
            onPressed: onBack,
          );
    final content = [?header, heading, ...children];

    if (desktop) {
      return Scaffold(
        backgroundColor: context.colors.surface,
        body: Row(
          children: [
            const Expanded(flex: 46, child: _BrandPanel()),
            Expanded(
              flex: 54,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(40),
                  child: SizedBox(
                    width: 420,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Space.xl,
                        children: [
                          if (back != null)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: back,
                            ),
                          ...content,
                          ?footer,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 20, 8),
              child: Row(
                children: [
                  back ?? const SizedBox.square(dimension: 44),
                  const Spacer(),
                  const DfLogo(width: 118),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.xl,
                    children: content,
                  ),
                ),
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) => ClipRect(
    child: ColoredBox(
      color: context.colors.sidebar,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const BrandWatermark(left: 90, top: 170, size: 760),
          Padding(
            padding: const EdgeInsets.all(Space.giant),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const DfLogo(width: 190, onNavy: true),
                const Spacer(),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Text(
                    context.l10n.brandPromise,
                    style: context.type.displaySmall!.copyWith(
                      fontSize: 34,
                      color: OnNavy.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The symbol cropped by its frame. It is not mirrored in Arabic, like the
/// logo. To place in a [Stack].
class BrandWatermark extends StatelessWidget {
  const BrandWatermark({
    super.key,
    required this.left,
    required this.top,
    required this.size,
    this.mint = false,
  });

  /// The lighter leaf of the last setup page.
  final bool mint;
  final double left;
  final double top;
  final double size;

  @override
  Widget build(BuildContext context) => Positioned(
    left: left,
    top: top,
    child: SvgPicture.asset(
      mint
          ? 'assets/brand/symbol_watermark_mint.svg'
          : 'assets/brand/symbol_watermark.svg',
      width: size,
      height: size,
      excludeFromSemantics: true,
    ),
  );
}
