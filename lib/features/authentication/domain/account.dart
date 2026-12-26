import 'package:equatable/equatable.dart';

/// The person signed in on this device.
class Account extends Equatable {
  const Account({required this.id, required this.email, this.fullName});

  final String id;
  final String email;
  final String? fullName;

  @override
  List<Object?> get props => [id, email, fullName];
}
