#!/usr/bin/env bash
# Applies every migration to an empty throwaway PostgreSQL and runs the pgTAP suite.
# With --with-app, also runs the application's synchronization engine against it.
# Needs PostgreSQL 16+ and the pgtap extension. With Docker, prefer: supabase test db
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bin="$(pg_config --bindir)"
dir="$(mktemp -d)"
as_pg() { if [ "$(id -u)" = 0 ]; then runuser -u postgres -- "$@"; else "$@"; fi; }
[ "$(id -u)" = 0 ] && chown postgres "$dir"
trap 'as_pg "$bin/pg_ctl" -D "$dir/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$dir"' EXIT
as_pg "$bin/initdb" -D "$dir/data" -U postgres -A trust >/dev/null
as_pg "$bin/pg_ctl" -D "$dir/data" -o "-k $dir -c listen_addresses='' -c fsync=off" -w start >/dev/null
run() { psql -h "$dir" -U postgres -X -q -v ON_ERROR_STOP=1 "$@"; }
run -f "$here/database/00_stub.psql"
for f in "$here"/../migrations/*.sql; do run -1 -f "$f"; done
echo "migrations applied"
run -c 'create extension pgtap with schema extensions'
status=0
for f in "$here"/database/*.test.sql; do
  echo "# $(basename "$f")"
  out="$(PGOPTIONS='-c search_path=public,extensions' run -At -f "$f" 2>&1)" || status=1
  echo "$out" | grep -v '^$'
  if echo "$out" | grep -Eq '^not ok|Looks like|ERROR'; then status=1; fi
done

echo "# concurrent pull"
# A slow transaction starts first and commits last. Its row must not be skipped.
uid=a0000000-0000-0000-0000-000000000001; prac=aaaaaaaa-0000-0000-0000-000000000000
login="select set_config('request.jwt.claims','{\"sub\":\"$uid\"}',false); set role authenticated;"
pull() { run -Atc "$login select 'rows=' || jsonb_array_length(sync_pull('$prac','services') -> 'rows')" | grep -o 'rows=[0-9]*'; }
run -Atc "insert into auth.users (id) values ('$uid'); $login select create_practice('$prac','A','Dr A')" >/dev/null
# Not patients: their file number makes one insert wait for the other.
row() { echo "insert into services (id, practice_id, name) values (gen_random_uuid(), '$prac', '$1');"; }
run -Atc "$login begin; $(row slow) select pg_sleep(2); commit;" >/dev/null &
sleep 0.7; run -Atc "$login $(row fast)" >/dev/null
during="$(pull)"; wait; after="$(pull)"
if [ "$during" = rows=0 ] && [ "$after" = rows=2 ]; then echo "ok - no row is skipped ($during, then $after)"
else echo "not ok - $during, then $after"; status=1; fi
if [ "${1:-}" = --with-app ]; then
  echo "# application"
  chmod 755 "$dir"
  (cd "$here/../.." && DENTALFLOW_TEST_PG="$dir" flutter test test/contract) || status=1
fi
exit $status
