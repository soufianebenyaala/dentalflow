-- A treatment is invoiced once. Two devices can prepare the same invoice offline:
-- the second one is refused when it is issued. Cancelling an invoice frees its
-- treatments.

create or replace function private.guard_invoice() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_ledger boolean := coalesce(current_setting('dentalflow.ledger', true), '') = 'on';
begin
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then raise exception 'an invoice starts as a draft' using errcode = 'DF003'; end if;
    new.number := null; new.issued_at := null; new.total_millimes := 0; new.vat_millimes := 0; new.paid_millimes := 0;
    return new;
  end if;
  if v_ledger then return new; end if;

  if new.paid_millimes <> old.paid_millimes or new.total_millimes <> old.total_millimes
    or new.vat_millimes <> old.vat_millimes or new.number is distinct from old.number
    or new.issued_at is distinct from old.issued_at then
    raise exception 'server computed invoice field' using errcode = 'DF003';
  end if;

  if old.status = 'draft' and new.status = 'issued' then
    select coalesce(sum(quantity * unit_price_millimes), 0) into new.total_millimes
    from public.invoice_items where invoice_id = new.id and deleted_at is null;
    if new.total_millimes = 0 then raise exception 'an issued invoice needs items' using errcode = 'DF004'; end if;
    -- The lock makes two invoices of the same treatment wait for each other.
    perform 1 from public.treatment_items t where t.id in (
      select treatment_item_id from public.invoice_items where invoice_id = new.id and deleted_at is null) order by t.id for update;
    if exists (
      select 1 from public.invoice_items mine
      join public.invoice_items other on other.treatment_item_id = mine.treatment_item_id and other.invoice_id <> mine.invoice_id
      join public.invoices i on i.id = other.invoice_id
      where mine.invoice_id = new.id and mine.deleted_at is null and other.deleted_at is null
        and i.status = 'issued' and i.deleted_at is null) then
      raise exception 'a treatment is already invoiced' using errcode = 'DF004';
    end if;
    select vat_rate_bp into new.vat_rate_bp from public.practices where id = new.practice_id;
    -- Prices include VAT, as in the design ("Dont TVA 7 %").
    new.vat_millimes := round(new.total_millimes::numeric * new.vat_rate_bp / (10000 + new.vat_rate_bp));
    new.issued_at := now();
    new.number := private.next_document_number(new.practice_id, 'invoice', new.invoice_date);
  elsif old.status = 'draft' then
    if new.status = 'cancelled' then raise exception 'delete a draft instead of cancelling it' using errcode = 'DF003'; end if;
  elsif old.status = 'issued' and new.status = 'cancelled' then
    if old.paid_millimes <> 0 then raise exception 'reverse the payments first' using errcode = 'DF004'; end if;
    if length(btrim(coalesce(new.cancel_reason, ''))) = 0 then raise exception 'a reason is required' using errcode = 'DF004'; end if;
    if (to_jsonb(new) - 'status' - 'cancel_reason') is distinct from (to_jsonb(old) - 'status' - 'cancel_reason') then
      raise exception 'invoice is issued' using errcode = 'DF002';
    end if;
  else
    raise exception 'invoice is issued' using errcode = 'DF002';
  end if;
  return new;
end $$;
