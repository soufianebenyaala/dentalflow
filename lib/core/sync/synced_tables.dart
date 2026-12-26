/// The synchronized tables, parents before children, with the permissions that
/// allow reading each one. An empty list means every member can read it.
///
/// It mirrors `private.register_synced_table` in the migrations. The server
/// decides; this only avoids asking for what it would refuse and removes local
/// copies when access is lost.
const Map<String, List<String>> syncedTables = {
  'practices': [],
  'practice_members': [],
  'role_permissions': [],
  'patients': ['patients'],
  'patient_alerts': ['patients'],
  'documents': ['patients'],
  'services': ['agenda', 'odontogram', 'billing', 'team_settings'],
  'appointments': ['agenda'],
  'consultations': ['clinical_notes'],
  'tooth_findings': ['odontogram'],
  'tooth_notes': ['odontogram'],
  'treatment_plans': ['odontogram', 'billing'],
  'treatment_items': ['odontogram', 'billing'],
  'medications': ['prescriptions'],
  'prescriptions': ['prescriptions'],
  'prescription_items': ['prescriptions'],
  'suppliers': ['inventory'],
  'inventory_items': ['inventory'],
  'inventory_movements': ['inventory'],
  'invoices': ['billing'],
  'invoice_items': ['billing'],
  'payments': ['billing'],
};
