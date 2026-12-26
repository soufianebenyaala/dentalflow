# Documents

Task: T0015. Designs: MDocs, MXray, DDocs.

## Purpose

Keep the X-rays, photos and PDF files of a patient, readable without a network.

## Requirements

- Take a photo, choose one in the gallery or import a file. JPEG, PNG and PDF, 50 MB at most.
- A new document is readable at once and sent when there is a network.
- Each document says where its file is: on this device, waiting to be sent, online only, or still on the device that added it.
- Zoom, inversion, notes, export and print.

## Domain

- **Entities:** `PatientDocument`, `FilePlace`, `FileFormat`
- **Repository contract:** `DocumentRepository`

## Data

- **Tables:** `documents` (synchronized), `document_files` (this device only, the content)
- **Storage:** private bucket `patient-documents`, path `<practice>/<patient>/<document>`
- **Transfer:** `FileTransfer`, after each successful cycle of the synchronization

## Choices

- Files are kept inside the encrypted database, not beside it: an X-ray must not be readable on a lost device.
- The record is sent first, because the server only takes the file of a document it knows. `uploaded_at` is written once the file has arrived.
- One refused file does not hold back the others. A lost connection stops the transfer until the next cycle.
- A file that is online only is downloaded when it is opened, never for the list. Its hash is compared with the record before it is kept.
- The type is read from the first bytes of the file, not from its name.
- Photos from the camera are reduced to 2560 px wide. An imported file is kept as it is.
- Signing out counts the files that were not sent as unsaved work.

## Limits

- DICOM files are refused with a clear message. The server accepts them, but nothing here can show them.
- Space on the device is never freed automatically.
- Exporting gives a readable copy to the application or folder the person chooses. It leaves the protection of DentalFlow.
- These views help reading an image. They are not a certified diagnostic tool.

## Presentation

- **State:** `DocumentsCubit`, `DocumentContentCubit`
- **Navigation:** `/documents`, `/documents/:patientId`, `/documents/:patientId/:documentId`, and a tab of the patient record

## Permissions

`patients`, as on the server.
