# Project assessment (T0001)

Date: 2026-12-26.

## 1. Repository

`soufianebenyaala/dentalflow` had no commit, branch or file. There was no implementation to compare with the designs and nothing to preserve. The repository is **public**.

## 2. Designs

Source: the "DentalFlow Brand Identity" canvas (https://claude.ai/artifact/4QcR4wf2YvrZVGvm65PAh8, version `1798291965-d33d`, private to its owner). It has 110 artboards on seven pages.

| Page | Content |
| --- | --- |
| Brand | Presentation, concept, nine logo variations, application icon, color and type, in use |
| Design system | Foundations (light and dark tokens, type, icons, spacing, radius, elevation) and components |
| Mobile | 49 screens, 390 px wide, French |
| Desktop | 23 screens, 1440 px wide, French |
| Dark theme | 6 mobile, 6 desktop |
| Arabic | 6 mobile, 6 desktop, right to left |
| English | 3 mobile, 3 desktop |

The artboards are working prototypes: tabs, dialogs, validation and synchronization states can be read from their source.

How they were inspected: every French artboard was rendered or read, with a representative set of the dark and Arabic ones. The English variants, and the dark and Arabic versions of the patient list, desktop patient record, agenda and clinical record, were listed but not opened. Compare them again when their feature is built.

### Screens by feature

| Feature | Mobile | Desktop |
| --- | --- | --- |
| Launch and sign-in | MSplash, MWelcome, MLogin, MRegister, MForgot, MReset | DSplash, DLogin, DRegister, DForgot |
| Practice setup | MPractice, MDentist, MClinicInfo, MInvite, MDone | DOnboard |
| Dashboard | MHome | DHome |
| Patients | MPatients, MPatient, MPatientNew | DPatients, DPatient |
| Appointments | MCalDay, MCalWeek, MApptNew, MAppt | DCalendar (day, week, month, list) |
| Clinical | MClinic, MConsult, MHistory, MOdonto | DClinical, DOdonto |
| Treatments | MTreatments, MPlan, MTreat | DTreatments |
| Prescriptions | MRx, MRxPreview | DRx |
| Documents | MDocs, MXray | DDocs |
| Billing | MInvoices, MInvoice, MInvoiceNew, MPayments, MReceipt | DInvoices, DInvoiceNew, DPayments |
| Inventory | MInventory, MProduct, MProductNew | DInventory |
| Reports | MReports | DReports |
| Staff | MStaff, MRoles | DStaff |
| Settings | MMore, MSettings, MSecurity, MStorage | DSettings (12 sections) |
| Subscription | MSub | DSub |
| Synchronization | MSync, MConflict, MStates | DSync |

### Rules the designs state

- One primary action per screen. Amber and red are kept for attention and clinical alerts, always with an icon and a label.
- "Offline is calm: work goes on and nothing is blocked."
- Allergies are shown at the top of every clinical screen.
- A finalized consultation is locked. A correction keeps its trace in the history.
- After a conflict, the other version stays readable for 30 days.
- Sections without access stay visible, with a padlock.
- A device that has already signed in opens with a local code when there is no network.

## 3. Missing screens

To be designed in the same visual language when their task starts.

| Missing | Needed by |
| --- | --- |
| E-mail confirmation after registration, accept an invitation | T0006, T0021 |
| Create and enter the local code | T0006 |
| Mobile month view, mobile notifications list and global search | T0011, T0010 |
| Patient edit on mobile, appointment edit form | T0010, T0011 |
| Amend a finalized consultation | T0012 |
| Cancel an invoice, reverse a payment | T0016 |
| Suppliers, preparing an order | T0018 |
| Expenses (in the brief, in no design) | Not scheduled |
| Reset password on desktop | T0006 |
| Tablet widths between 390 and 1440 px | T0009 |

## 4. Inconsistencies and how they are handled

| Finding | Handling |
| --- | --- |
| The brief asks for a **free and a premium plan**. The design shows a free trial, then "Solo" and "Cabinet" plans with `[Prix]` in place of prices. | Product decision for the owner. Blocks T0022 only. |
| Invoice numbers are shown and editable while creating an invoice, also offline. Two offline devices would produce the same number. | The server assigns the number. See [ADR-0005](decisions/0005-server-assigned-document-numbers.md). |
| Mobile setup has 5 steps, desktop has 4 with opening hours in their own step. | Same data, two layouts. |
| "Simuler un état", "Voir l'application en tant que" and "États de l'interface" are prototype controls. | Not built. |
| The prescription screen hides amoxicillin for a penicillin allergy. | Needs contraindication codes on the medication list. A warning aid only, never presented as complete. |
| Waiting operations have different times on mobile and desktop, and file counts differ (8 or 6). | Sample data, ignored. |
| SMS reminders are switched on in settings. | Needs a paid SMS provider. Off by default, not scheduled. |
| Three fixed roles, and "titulaire" (owner) as a mention. | `role` plus an `is_owner` flag. |
| Amounts use three decimals in documents, none in key figures. | Follow the design. |

## 5. External constraints found

These come from public sources, not from legal advice. Confirm them with the authority or a professional.

- **Health data hosting.** Guides published for the Tunisian data protection authority (INPDP) say health data processing needs a declaration and prior authorization, and that hosting outside the national territory is not allowed ([sector guide](https://rm.coe.int/guide-de-sensibilisation-a-la-protection-des-donnees-personnelles-dans/1680a8dd2f), written mainly for research, and [guide for physicians](https://rm.coe.int/protection-des-donnees-personnelles-guide-pratique-a-destination-des-m/1680a8dd33), which asks for a host accredited for health data). Supabase has no region in Tunisia. **The hosted project may only hold invented data until this is settled.** See [ADR-0004](decisions/0004-supabase-hosting.md).
- **Law in motion.** A bill replacing the 2004 data protection law was still in committee according to a [law firm note](https://globallawexperts.com/tunisia-moves-replace-its-twentyyearold-data/) updated in November 2026.
- **Electronic invoicing.** The 2026 finance law extends it to services ([KPMG](https://kpmg.com/tn/fr/insights/circulaires-fiscales/extension-champ-application-facture-electronique.html)). Whether medical professions are covered is disputed ([October 2026](https://www.tunisienumerique.com/facturation-electronique-lordre-des-medecins-maintient-ses-reserves/)).
- **Invoice numbering.** The VAT code requires an uninterrupted series ([article 18](https://chaexpert.com/documents/Code%20de%20la%20taxe%20sur%20la%20valeur%20ajout%C3%A9e%202022.pdf)).
- **VAT rate.** The 7 % of the design was not confirmed. It is a practice setting.
