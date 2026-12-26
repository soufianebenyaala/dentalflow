import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/app_theme.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_switch.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/core/widgets/df_tabs.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:material_ui/material_ui.dart';

/// Every component on one page, with invented data and no server:
/// `flutter run -t lib/gallery.dart`. Not part of the application.
void main() => runApp(const Gallery());

class Gallery extends StatelessWidget {
  const Gallery({
    super.key,
    this.mode = ThemeMode.system,
    this.locale = const Locale('fr'),
  });

  final ThemeMode mode;
  final Locale locale;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: mode,
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: const Scaffold(body: SafeArea(child: GalleryPage())),
  );
}

class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  static void _ignore() {}

  int _segment = 1;
  int _chip = 0;
  int _tab = 0;
  bool _switch = true;
  bool _ascending = true;

  @override
  Widget build(BuildContext context) {
    final sections = [
      const _Section('Boutons', [
        Wrap(
          spacing: Space.md,
          runSpacing: Space.md,
          children: [
            DfButton(label: 'Primaire', onPressed: _ignore),
            DfButton(
              label: 'Secondaire',
              kind: DfButtonKind.secondary,
              onPressed: _ignore,
            ),
            DfButton(
              label: 'Consultation',
              icon: DfIcons.stethoscope,
              kind: DfButtonKind.consultation,
              onPressed: _ignore,
            ),
            DfButton(
              label: 'Supprimer',
              kind: DfButtonKind.destructive,
              onPressed: _ignore,
            ),
            DfButton(
              label: 'Compact',
              kind: DfButtonKind.secondary,
              size: DfButtonSize.compact,
              onPressed: _ignore,
            ),
            DfButton(label: 'Inactif', onPressed: null),
            DfIconButton(
              icon: DfIcons.printer,
              label: 'Imprimer',
              outlined: true,
              onPressed: _ignore,
            ),
          ],
        ),
      ]),
      _Section('Sélection', [
        DfSegments(
          value: _segment,
          options: const {0: 'Jour', 1: 'Semaine', 2: 'Mois'},
          onChanged: (value) => setState(() => _segment = value),
        ),
        DfChips(
          label: 'Statut',
          value: _chip,
          options: const {0: 'Tous', 1: 'Impayées', 2: 'Payées'},
          onChanged: (value) => setState(() => _chip = value),
        ),
        DfTabs(
          value: _tab,
          options: const {0: 'Synthèse', 1: 'Documents', 2: 'Paiements'},
          onChanged: (value) => setState(() => _tab = value),
        ),
        DfSwitch(
          label: 'Rappel par SMS',
          value: _switch,
          onChanged: (value) => setState(() => _switch = value),
        ),
      ]),
      _Section('Champs', [
        const DfTextField(
          label: 'Nom et prénom',
          initialValue: 'Amira Ben Salah',
        ),
        DfSelect(
          label: 'Rôle',
          value: 0,
          options: const {0: 'Dentiste', 1: 'Secrétaire'},
          onChanged: (_) {},
        ),
        const DfTextField(
          label: 'E-mail',
          isRequired: true,
          initialValue: 'leila@',
          error: 'Saisissez un e-mail valide',
        ),
      ]),
      const _Section('Statuts et alertes', [
        Wrap(
          spacing: Space.md,
          runSpacing: Space.md,
          children: [
            DfBadge(label: 'Planifié', icon: DfIcons.calendar),
            DfBadge(
              label: 'Confirmé',
              icon: DfIcons.check,
              tone: DfTone.positive,
            ),
            DfBadge(
              label: 'En salle d’attente',
              icon: DfIcons.clock,
              tone: DfTone.attention,
            ),
            DfBadge(label: 'En cours', icon: DfIcons.play, tone: DfTone.active),
            DfBadge(
              label: 'Annulé',
              icon: DfIcons.close,
              tone: DfTone.quiet,
              struck: true,
            ),
            DfBadge(label: 'Absent', icon: DfIcons.warning, tone: DfTone.alert),
          ],
        ),
        DfAlert(
          title: 'Allergie pénicilline',
          body: 'Préférer un macrolide.',
          icon: DfIcons.warning,
          tone: DfTone.alert,
        ),
        DfAlert(
          title: 'Tout est synchronisé',
          icon: DfIcons.cloud,
          tone: DfTone.positive,
        ),
      ]),
      const _Section('Liste et chargement', [
        DfCard(
          padding: EdgeInsets.symmetric(horizontal: Space.lg),
          child: Column(
            children: [
              DfListRow(
                title: 'FAC-2027-014',
                subtitle: 'Amira Ben Salah',
                icon: DfIcons.document,
                trailing: DfBadge(
                  label: 'Partielle',
                  icon: DfIcons.clock,
                  tone: DfTone.attention,
                ),
              ),
              DfListRow(
                title: 'Amira Ben Salah',
                subtitle: '34 ans',
                leading: DfInitials('Amira Ben Salah', size: 40),
                onTap: _ignore,
                last: true,
              ),
            ],
          ),
        ),
        DfListSkeleton(label: 'Chargement', rows: 2),
      ]),
      _Section('Vide et fenêtres', [
        const DfCard(
          child: DfMessageState(
            icon: DfIcons.calendar,
            title: 'Aucun rendez-vous',
            body: 'Ajoutez le premier de la journée.',
          ),
        ),
        Wrap(
          spacing: Space.md,
          runSpacing: Space.md,
          children: [
            DfButton(
              label: 'Ouvrir',
              kind: DfButtonKind.secondary,
              onPressed: () => showDfPanel<void>(
                context,
                title: 'Changer le statut',
                builder: (_) => const Text('Contenu'),
              ),
            ),
            DfButton(
              label: 'Confirmer',
              kind: DfButtonKind.secondary,
              onPressed: () => showDfToast(context, 'Fiche enregistrée'),
            ),
          ],
        ),
      ]),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= Breakpoint.sidebar ? 2 : 1;
        final width =
            (box.maxWidth - 2 * Space.xxl - (columns - 1) * Space.xxl) /
            columns;
        return ListView(
          padding: const EdgeInsets.all(Space.xxl),
          children: [
            Wrap(
              spacing: Space.xxl,
              runSpacing: Space.huge,
              children: [
                for (final section in sections)
                  SizedBox(width: width, child: section),
              ],
            ),
            if (columns > 1) ...[
              const SizedBox(height: Space.huge),
              DfTable<(String, String, String)>(
                sortedBy: 'name',
                ascending: _ascending,
                onSort: (_) => setState(() => _ascending = !_ascending),
                onOpen: (_) {},
                rows: const [
                  ('Amira Ben Salah', '34', '120,000 DT'),
                  ('Karim Jelassi', '51', '0,000 DT'),
                ],
                columns: [
                  DfColumn(
                    label: 'Patient',
                    flex: 4,
                    sortKey: 'name',
                    cell: (_, row) => Text(row.$1),
                  ),
                  DfColumn(
                    label: 'Âge',
                    flex: 1,
                    cell: (_, row) => Text(row.$2),
                  ),
                  DfColumn(
                    label: 'Reste à payer',
                    flex: 2,
                    end: true,
                    cell: (_, row) =>
                        Text(row.$3, textDirection: TextDirection.ltr),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.lg,
    children: [
      Text(title, style: context.type.headlineSmall),
      ...children,
    ],
  );
}
