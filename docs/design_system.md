# Design system

Source of truth: the "Foundations" and "Components" artboards. In code: `lib/app/theme/` for tokens, `lib/core/widgets/` for components. No color, size or text style is written directly in a feature.

## Color

| Token | Light | Dark |
| --- | --- | --- |
| Page background | `#F5F8FA` | `#0A1B2A` |
| Surface | `#FFFFFF` | `#12304A` |
| Quiet surface | `#F0F4F7` | `#1A3D5A` |
| Line | `#DFE6EC` | `#28496A` |
| Control border | `#8296A8` | `#5D7F9C` |
| Text | `#1D2939` | `#E8EFF4` |
| Secondary text | `#667085` | `#A9BBCA` |
| Heading | `#12304A` | `#FFFFFF` |
| Primary action | `#12304A` | `#65D6C5` |
| Brand accent | `#13A89E` | `#65D6C5` |
| Link, teal text | `#0B7A73` | `#65D6C5` |
| Selected, positive | `#E3F5F2` | `#174A57` |
| Attention, fill and text | `#FFF1D6`, `#8A5200` | `#40351F`, `#F6C878` |
| Clinical alert, fill and text | `#FDECEA`, `#B4322A` | `#472A33`, `#FFA59C` |

Text on teal is `#08202F`. Amber and red are for attention and clinical alerts only, always with an icon and a label.

## Type

Plus Jakarta Sans for Latin, IBM Plex Sans Arabic for Arabic, both under the Open Font License and bundled, so text looks the same offline. Weights 400 to 700. Nothing smaller than 12.5.

| Style | Size / weight |
| --- | --- |
| Page title, desktop | 26 / 700 |
| Key figure | 24 / 700 |
| Section title | 17 / 700 |
| Body | 15 / 400 |
| Label | 14 / 600 |
| Support | 13.5 / 400 |

Figures in tables use tabular digits.

## Space, corners, elevation

- Spacing: 4, 8, 12, 16, 18, 24, 32, 48.
- Radius: 8 badge and segment, 10 button and field, 12 table and alert, 14 card, 20 sheet and dialog.
- Borders do most of the work. Only sheets, dialogs and toasts have a shadow: `0 20 60`, `#12304A` at 22 % (black at 50 % in dark).

## Icons and logo

- Icons: 24 grid, 1.8 line, rounded ends, from the design.
- The logo files are exported from the canvas and never redrawn. On navy, use the reversed version.
- **The "now" marker**: the teal cusp of the symbol marks the current place (active menu, current time, latest event). It is decorative and never the only sign.

## Components

Buttons (primary, secondary, consultation, destructive, compact, icon), segmented control, filter chips, tabs, switch, text field, select, status badge, alert, appointment card, list row, table, dialog, sheet, toast, synchronization panel, and the loading, empty and error states.

They are in `lib/core/widgets/`. `flutter run -t lib/gallery.dart` shows them all, without a server. Reference images are in `test/core/widgets/goldens/` and are made on Linux: after a wanted change, run `flutter test --update-goldens test/core/widgets` and look at the images.

Built with the feature that needs them: appointment card (T0011), tooth (T0013), synchronization panel (T0023).

- A short task opens with `showDfPanel`: a sheet on mobile, a dialog on desktop. A success is confirmed with `showDfToast`. A failure uses an alert, which stays.
- One primary action per screen.
- Loading shows the shape of the content. Empty says what to do next. Error says what happened and that data is safe.
- Touch targets are at least 44 on mobile. Focus is a 2.5 teal outline.

## Right to left

The interface mirrors with the text direction. **The dental chart does not**: tooth 18 stays on the left, as on the Arabic artboards. Phone numbers, file numbers and amounts keep their left to right order.

## Layout

| Width | Layout |
| --- | --- |
| Under 840 | One column, bottom bar |
| 840 to 1199 | Sidebar with icons |
| 1200 and more | Full sidebar, two or three columns, tables |

The limits between 390 and 1440 are not in the design and are our choice.
