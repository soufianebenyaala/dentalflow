import 'package:dentalflow/features/appointments/domain/appointment.dart';

import 'fake_appointments.dart';

/// Monday 11 January 2027 of the design, at 10:24 in Tunis.
final designNow = DateTime.utc(2027, 1, 11, 9, 24);

final designAppointments = [
  visit(
    'v1',
    'Nizar Hammami',
    8,
    30,
    duration: 30,
    reason: 'Contrôle annuel',
    status: AppointmentStatus.done,
  ),
  visit('v2', 'Rim Ayari', 9, 0, status: AppointmentStatus.done),
  visit(
    'v3',
    'Hedi Chaabane',
    9,
    45,
    reason: 'Essayage de prothèse',
    status: AppointmentStatus.inProgress,
  ),
  visit(
    'v4',
    'Amira Ben Salah',
    10,
    30,
    reason: 'Soin de carie, dent 16',
    status: AppointmentStatus.waiting,
  ),
  visit(
    'v5',
    'Yasmine Khelifi',
    11,
    15,
    duration: 30,
    reason: 'Scellement, dent 84',
    status: AppointmentStatus.confirmed,
  ),
  visit(
    'v6',
    'Mohamed Trabelsi',
    14,
    0,
    duration: 60,
    reason: 'Extraction, dent 48',
    status: AppointmentStatus.confirmed,
  ),
  visit('v7', 'Salma Bouazizi', 15, 0),
  visit(
    'v8',
    'Walid Mejri',
    16,
    0,
    duration: 60,
    reason: 'Traitement de canal, dent 36',
  ),
  visit('v9', 'Rim Ayari', 9, 0, day: 12),
  visit('v10', 'Nizar Hammami', 9, 0, day: 14),
  visit('v11', 'Salma Bouazizi', 10, 0, day: 14),
];
