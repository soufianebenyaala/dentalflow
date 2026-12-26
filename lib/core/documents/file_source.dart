import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:image_picker/image_picker.dart';

class SourceFile {
  const SourceFile(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

/// Where a new document comes from. Methods return null when the person
/// changes their mind, and throw when the file cannot be read.
abstract interface class FileSource {
  /// Phones and tablets. A computer imports files.
  bool get hasCamera;

  Future<SourceFile?> takePhoto();
  Future<SourceFile?> chooseImage();
  Future<SourceFile?> chooseFile();
}

class SystemFileSource implements FileSource {
  const SystemFileSource();

  static const _types = XTypeGroup(
    label: 'JPEG, PNG, PDF',
    extensions: ['jpg', 'jpeg', 'png', 'pdf'],
    mimeTypes: ['image/jpeg', 'image/png', 'application/pdf'],
    uniformTypeIdentifiers: ['public.jpeg', 'public.png', 'com.adobe.pdf'],
  );

  /// Enough to zoom on a tooth, a tenth of the size of a raw photo.
  static const _photoWidth = 2560.0;
  static const _quality = 88;

  @override
  bool get hasCamera => Platform.isAndroid || Platform.isIOS;

  @override
  Future<SourceFile?> takePhoto() => _pick(ImageSource.camera);

  @override
  Future<SourceFile?> chooseImage() => _pick(ImageSource.gallery);

  Future<SourceFile?> _pick(ImageSource source) async => _read(
    await ImagePicker().pickImage(
      source: source,
      maxWidth: source == ImageSource.camera ? _photoWidth : null,
      // Also turns the HEIC format of iPhones into JPEG.
      imageQuality: _quality,
      requestFullMetadata: false,
    ),
  );

  @override
  Future<SourceFile?> chooseFile() async =>
      _read(await openFile(acceptedTypeGroups: const [_types]));

  Future<SourceFile?> _read(XFile? file) async =>
      file == null ? null : SourceFile(file.name, await file.readAsBytes());
}
