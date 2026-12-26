-- The people who write consultations see who changed them and when. The log
-- holds the names of the fields, never their content.
alter policy "team managers read" on public.audit_log
  using (practice_id in (select private.practices_with('team_settings'))
    or (entity_table = 'consultations' and practice_id in (select private.practices_with('clinical_notes'))));
alter policy "team managers read" on public.audit_log rename to "managers read all, clinicians read consultations";
