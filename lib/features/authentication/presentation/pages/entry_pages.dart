import 'package:dentalflow/app/localization/failure_text.dart';
import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_form.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_scaffold.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// While local data opens. It also carries the only failure possible before
/// the application: a first loading without an answer of the server.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state;
    if (session is SessionUnavailable) {
      return Scaffold(
        body: SafeArea(
          child: DfMessageState(
            icon: DfIcons.cloudOff,
            title: context.l10n.unavailableTitle,
            body: context.l10n.failure(session.failure),
            action: Column(
              spacing: Space.sm,
              children: [
                DfButton(
                  label: context.l10n.retry,
                  onPressed: context.read<SessionCubit>().retry,
                ),
                DfButton(
                  label: context.l10n.signOut,
                  kind: DfButtonKind.ghost,
                  onPressed: context.read<SessionCubit>().signOut,
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: context.colors.sidebar,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: Space.xxl,
          children: [
            const DfSymbol(size: 76, onNavy: true),
            Text(
              context.l10n.openingData,
              style: context.type.bodyMedium!.copyWith(color: OnNavy.secondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// First page on mobile. Desktop starts with the sign-in page.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final language = Localizations.localeOf(context).languageCode;
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  height: box.maxHeight * 0.53,
                  color: context.colors.sidebar,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    fit: StackFit.expand,
                    children: [
                      const BrandWatermark(left: -20, top: 70, size: 470),
                      Positioned(
                        top: MediaQuery.paddingOf(context).top + 14,
                        left: 24,
                        child: const DfLogo(width: 150, onNavy: true),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.md,
                    children: [
                      Text(
                        l10n.welcomeTitle,
                        style: context.type.headlineLarge!.copyWith(
                          fontSize: 30,
                        ),
                      ),
                      Text(l10n.welcomeBody, style: context.type.bodyLarge),
                      const SizedBox(height: 6),
                      DfButton(
                        label: l10n.createPractice,
                        size: DfButtonSize.large,
                        onPressed: () => context.go(Routes.register),
                      ),
                      DfButton(
                        label: l10n.haveAccount,
                        size: DfButtonSize.large,
                        kind: DfButtonKind.secondary,
                        onPressed: () => context.go(Routes.login),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: Space.lg,
                        children: [
                          Text(l10n.language, style: context.type.bodySmall),
                          for (final (choice, name) in const [
                            (AppLanguage.french, 'Français'),
                            (AppLanguage.arabic, 'العربية'),
                            (AppLanguage.english, 'English'),
                          ])
                            if (choice.code != language)
                              TextLink(
                                name,
                                onPressed: () => context
                                    .read<SettingsCubit>()
                                    .setLanguage(choice),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
