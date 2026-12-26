# Settings

Task: T0019. Designs: MSettings, MSecurity, MStorage, DSettings.

## Purpose

Change what the practice shares, what the person shows, and how this device behaves.

## Requirements

- Practice: name, phone, tax number, address, opening hours, proposed length and step of appointments, VAT rate, prefixes and text of invoices. Permission `team_settings`.
- Person: displayed name, and for a dentist the licence number and the specialty.
- Device: language, theme, local code, fingerprint or face, delay before locking, local storage.
- Account: password, sign out here, elsewhere or with the local data.

## Domain

- **Entities:** `PracticeSettings`, `OwnProfile`, `LocalStorage`, `DeviceSettings`
- **Rules:** `PracticeRules`, the same as the constraints of the server
- **Contracts:** `PracticeSettingsRepository`, `LocalStorageRepository`, `Biometrics`

## Choices

- Practice and profile are saved offline and only the changed fields are sent, so that two people can change two sections.
- A day has a morning and an afternoon, as in the design. A day without a break is a long morning.
- A fingerprint or a face replaces the local code and never exists without it: the code stays the way in when the reader fails. It is tried once before it is accepted. The choice is stored with the code in the key store of the system, and a new or removed code cancels it.
- On Windows, Windows Hello decides between face, finger and PIN. Linux has no reader.
- Changing the password asks for the current one: an open application is not enough to take the account.
- Sections stay in one page, so that changing section keeps the page.

## Not in the application

- The list of connected devices: the server does not give it to applications. "Sign out other devices" covers the lost phone.
- The switch for SMS reminders: no SMS provider is chosen, and a switch that sends nothing would mislead.
- The space left on the device and the automatic backup of a computer: the server holds the copy, and the local one is encrypted.
- The offer of subscriptions, postponed by the owner.

## Limits

- The fingerprint, the face and Windows Hello were not tried on a device.
- The opening of the application is protected by the code or the reader. The key of the database itself is in the key store of the system and is not tied to them.

## Presentation

- **State:** `PracticeSettingsCubit`, `StorageCubit`, `AccountSecurityCubit`, `LocalCodeCubit`, `SettingsCubit`
- **Navigation:** `/settings`, `/settings/<section>`

## Tests

- Only changed fields are queued, whatever the order of the days.
- The reader opens the application only when it was chosen, and the code still works.
- Files that were not sent never leave the device.
