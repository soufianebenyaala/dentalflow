import 'dart:typed_data';

import 'package:equatable/equatable.dart';

enum DocumentKind { xray, photo, pdf }

/// Where the file can be read.
enum FilePlace {
  /// Here and on the server.
  device,

  /// Here only, until it is sent.
  waiting,

  /// Read from the server when it is opened.
  online,

  /// Not sent yet by the device that added it.
  elsewhere,
}

class PatientDocument extends Equatable {
  const PatientDocument({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.kind,
    required this.title,
    required this.sizeBytes,
    required this.place,
    this.day,
    this.caption = '',
    this.addedBy,
  });

  final String id;
  final String patientId;
  final String patientName;
  final DocumentKind kind;
  final String title;
  final int sizeBytes;
  final FilePlace place;

  /// When it was taken. Only its day has a meaning.
  final DateTime? day;
  final String caption;
  final String? addedBy;

  bool get isOnDevice =>
      place == FilePlace.device || place == FilePlace.waiting;

  @override
  List<Object?> get props => [
    id,
    patientId,
    patientName,
    kind,
    title,
    sizeBytes,
    place,
    day,
    caption,
    addedBy,
  ];
}

/// What a file really is, read from its first bytes: its name can lie.
enum FileFormat {
  jpeg('image/jpeg'),
  png('image/png'),
  pdf('application/pdf');

  const FileFormat(this.mimeType);

  static const maxBytes = 50 * 1024 * 1024;

  final String mimeType;

  static FileFormat? of(Uint8List bytes) {
    bool starts(List<int> signature) =>
        bytes.length > signature.length &&
        signature.indexed.every((pair) => bytes[pair.$1] == pair.$2);
    if (starts(const [0xFF, 0xD8, 0xFF])) return jpeg;
    if (starts(const [0x89, 0x50, 0x4E, 0x47])) return png;
    if (starts(const [0x25, 0x50, 0x44, 0x46])) return pdf;
    return null;
  }
}
