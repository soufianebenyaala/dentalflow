import 'package:dentalflow/core/error/result.dart';
import 'package:equatable/equatable.dart';

/// What the application keeps on this device, in bytes.
class LocalStorage extends Equatable {
  const LocalStorage({
    this.records = 0,
    this.xrays = 0,
    this.photos = 0,
    this.pdfs = 0,
    this.free = 0,
  });

  /// Everything but files: patients, appointments, invoices and the rest.
  final int records;
  final int xrays;
  final int photos;
  final int pdfs;

  /// Files that the server has too: they can leave this device.
  final int free;

  int get total => records + xrays + photos + pdfs;

  @override
  List<Object?> get props => [records, xrays, photos, pdfs, free];
}

abstract interface class LocalStorageRepository {
  Future<Result<LocalStorage>> measure();

  /// Removes from this device the files that the server has. They come back
  /// when they are opened. A file that was not sent stays.
  Future<Result<void>> freeSentFiles();
}
