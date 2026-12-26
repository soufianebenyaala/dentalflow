-- File numbers given by the server, and "no known allergy" as an explicit answer.

-- An empty list of allergies may mean that nobody asked. This says the question was answered.
alter table public.patients add column no_known_allergies boolean not null default false;

-- File numbers do not start again each year: they use the year 0.
alter table public.document_counters drop constraint document_counters_kind_check;
alter table public.document_counters add constraint document_counters_kind_check check (kind in ('invoice', 'receipt', 'patient'));

create function private.guard_patient() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_n integer;
begin
  if tg_op = 'UPDATE' then
    if new.file_number is distinct from old.file_number then
      raise exception 'server assigned file number' using errcode = 'DF003';
    end if;
    return new;
  end if;
  insert into public.document_counters as c (practice_id, kind, year, last_number) values (new.practice_id, 'patient', 0, 1)
  on conflict (practice_id, kind, year) do update set last_number = c.last_number + 1
  returning last_number into v_n;
  new.file_number := 'P-' || lpad(v_n::text, greatest(4, length(v_n::text)), '0');
  return new;
end $$;
revoke execute on function private.guard_patient() from public, anon;
create trigger a_guard_patient before insert or update on public.patients for each row execute function private.guard_patient();
