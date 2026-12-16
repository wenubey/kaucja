#!/usr/bin/env bash
# Seeds public.points from OpenStreetMap. Downloads the Geofabrik Poland extract (cached, md5-verified),
# filters the admin_level=4 boundaries, the whitelisted chains and both bottle-return machine schemes with
# osmium, loads the raw GeoJSONSeq lines into staging with psql \copy and calls private.apply_osm_seed()
# once. Re-runnable: a second run on the same extract reports 0 inserted, 0 updated, 0 hidden, 0 restored.
# Run from anywhere:
#   tools/seed/seed.sh
# Settings come from the environment or from ${SEED_ENV_FILE:-tools/seed/.env} (untracked, chmod 600).
# An explicit SEED_DB_URL in the environment overrides the env file.
#   SEED_DB_URL    prod: the Supabase session pooler string (Dashboard -> Connect -> Session pooler,
#                  port 5432, user postgres.<project-ref>; D-29) ending in ?sslmode=require. A remote
#                  target always uses TLS. Local stack:
#                  postgresql://postgres:postgres@127.0.0.1:55322/postgres
#   SEED_WORK_DIR  cache for the ~2 GB extract and the filtered files (default ~/.cache/kaucja-seed)
#   SEED_PBF_URL   extract to download (default: Geofabrik Poland)
#   PSQL           psql binary (default psql, else /opt/homebrew/opt/libpq/bin/psql)
# Needs osmium-tool, psql from libpq and curl (brew install osmium-tool libpq). See tools/seed/README.md.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"

explicit_db_url="${SEED_DB_URL-}"
env_file="${SEED_ENV_FILE:-$root/tools/seed/.env}"
if [ -f "$env_file" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$env_file"
  set +a
fi
if [ -n "$explicit_db_url" ]; then
  SEED_DB_URL="$explicit_db_url"
fi
unset explicit_db_url
: "${SEED_DB_URL:?is not set: use the session pooler string for prod, see tools/seed/README.md}"

work="${SEED_WORK_DIR:-$HOME/.cache/kaucja-seed}"
pbf_url="${SEED_PBF_URL:-https://download.geofabrik.de/europe/poland/poland-latest.osm.pbf}"
psql="${PSQL:-psql}"
if ! command -v "$psql" >/dev/null 2>&1 && [ -x /opt/homebrew/opt/libpq/bin/psql ]; then
  psql=/opt/homebrew/opt/libpq/bin/psql
fi

log() { printf '[%s] %s\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf 'seed: %s\n' "$*" >&2; exit 1; }
sql() { "$psql" "$SEED_DB_URL" -v ON_ERROR_STOP=1 -tAc "$1"; }

# Preflight: tools, then the target. Only the host and the database name are printed, never the URL.
for tool in osmium curl "$psql"; do
  command -v "$tool" >/dev/null 2>&1 || die "$tool not found (brew install osmium-tool libpq)"
done
case "$SEED_DB_URL" in
  postgres://* | postgresql://*) ;;
  *) die "the database setting must be a postgresql:// URL" ;;
esac
case "$work" in
  *"'"*) die "SEED_WORK_DIR must not contain a single quote" ;;
esac
target="${SEED_DB_URL#*://}"
target="${target##*@}"
host="${target%%/*}"
db="postgres"
case "$target" in
  */*) db="${target#*/}"; db="${db%%\?*}" ;;
esac
log "Target: host ${host%%\?*}, database ${db:-postgres}"

# TLS for every non-local target. libpq's default, sslmode=prefer, falls back to plaintext when anyone on
# the path refuses TLS, which would expose the prod password or session. libpq takes a URL parameter
# over the environment, and hostaddr over host. Loopback and unix sockets need no TLS.
url_param() {
  local query
  case "$SEED_DB_URL" in *\?*) ;; *) return 0 ;; esac
  query="&${SEED_DB_URL#*\?}&"
  case "$query" in
    *"&$1="*) query="${query##*&"$1"=}"; printf '%s' "${query%%&*}" ;;
  esac
}
conn_host="$(url_param hostaddr)"
[ -n "$conn_host" ] || conn_host="${PGHOSTADDR-}"
[ -n "$conn_host" ] || conn_host="$(url_param host)"
[ -n "$conn_host" ] || conn_host="${host%%\?*}"
[ -n "$conn_host" ] || conn_host="${PGHOST-}"
case "$conn_host" in
  *,*) remote=1 ;;
  '' | /* | %2[Ff]* | localhost | localhost:* | 127.0.0.1 | 127.0.0.1:* | ::1 | '[::1]' | '[::1]:'*)
    remote=0 ;;
  *) remote=1 ;;
esac
if [ "$remote" = 1 ]; then
  ssl_mode="$(url_param sslmode)"
  [ -n "$ssl_mode" ] || ssl_mode="${PGSSLMODE-}"
  case "$ssl_mode" in
    require | verify-ca | verify-full) ;;
    '') export PGSSLMODE=require ;;
    disable | allow | prefer) die "a remote target needs sslmode=require or verify-full, not $ssl_mode" ;;
    *) die "a remote target needs sslmode=require or verify-full; the sslmode setting is not valid" ;;
  esac
fi
unset conn_host remote ssl_mode
sql 'select 1' >/dev/null

# Filter values come from public.chains, the single source of truth for the whitelist (D-24).
bad="$(sql "select count(*) from public.chains c, unnest(c.wikidata || c.aliases) v
            where strpos(v, ',') > 0 or strpos(v, chr(10)) > 0 or v = ''")"
[ "$bad" = 0 ] || die "$bad chain wikidata/alias values are empty or contain a comma or newline"
wikidata="$(sql "select string_agg(distinct q, ',' order by q) from public.chains c, unnest(c.wikidata) q")"
# osmium matches tag values case-sensitively, but the SQL matches brand and name case-insensitively.
# So osmium gets every alias as written plus its lower, upper and initcap spellings (LEWIATAN, groszek,
# żabka), and the SQL decides. Any other mixed-case spelling still needs its own alias.
names="$(sql "select string_agg(distinct v, ',' order by v)
              from public.chains c, unnest(c.aliases) a,
                   lateral (values (a), (lower(a)), (upper(a)), (initcap(a))) x(v)")"
[ -n "$wikidata" ] && [ -n "$names" ] || die "public.chains has no wikidata ids or aliases"

# Download (skipped when the cached copy is current), then check it against Geofabrik's published md5.
mkdir -p "$work"
pbf="$work/$(basename "$pbf_url")"
log "Downloading $pbf_url"
if [ -f "$pbf" ]; then
  curl -fL -z "$pbf" -o "$pbf.part" "$pbf_url"
else
  curl -fL -o "$pbf.part" "$pbf_url"
fi
if [ -s "$pbf.part" ]; then
  mv "$pbf.part" "$pbf"
fi
rm -f "$pbf.part"
expected="$(curl -fsSL "$pbf_url.md5" | awk '{print $1}')"
if command -v md5 >/dev/null 2>&1; then
  actual="$(md5 -q "$pbf")"
else
  actual="$(md5sum "$pbf" | awk '{print $1}')"
fi
if [ "${#expected}" -ne 32 ] || [ "$expected" != "$actual" ]; then
  die "md5 mismatch for $pbf (published ${expected:-none}, local $actual): delete the file and re-run"
fi
ts="$(osmium fileinfo -g header.option.osmosis_replication_timestamp "$pbf")"
ts_pattern='^[0-9T:Z-]+$'
[[ "$ts" =~ $ts_pattern ]] || die "unexpected replication timestamp in $pbf"
log "Extract verified (md5 $actual), OSM data as of $ts"

# Boundaries: one tag only, because osmium ORs filter expressions (Pitfall 6); SQL keeps the rest.
# -t strips the tags of referenced objects: the voivodeships list powiats as subareas, and osmium adds
# members recursively, so without it the export also holds every gmina, parish and tagged member way
# (51k lines, 341 MB instead of 22 lines, 7 MB). Untagged objects are not exported.
log "Filtering admin_level=4 boundaries"
osmium tags-filter "$pbf" r/admin_level=4 -t -o "$work/admin4.osm.pbf" --overwrite
osmium export "$work/admin4.osm.pbf" --geometry-types=polygon -a type,id \
  -x print_record_separator=false -f geojsonseq -o "$work/admin4.geojsonseq" --overwrite

# Points: chains by wikidata, brand or name (case variants), plus both machine schemes. The leading * on
# vending is a substring match, so list values like drinks;bottle_return are kept (A3).
log "Filtering chains and bottle-return machines"
osmium tags-filter "$pbf" "nwr/brand:wikidata=$wikidata" "nwr/brand=$names" "nwr/name=$names" \
  "nwr/vending=*bottle_return" "nwr/recycling_type=reverse_vending_machine" \
  -o "$work/poi.osm.pbf" --overwrite
osmium export "$work/poi.osm.pbf" --geometry-types=point,polygon -a type,id \
  -x print_record_separator=false -f geojsonseq -o "$work/poi.geojsonseq" --overwrite
boundary_lines="$(wc -l < "$work/admin4.geojsonseq" | tr -d ' ')"
poi_lines="$(wc -l < "$work/poi.geojsonseq" | tr -d ' ')"

# Load: CSV with control-character quote and delimiter, because text COPY would eat JSON backslashes.
log "Loading $boundary_lines boundary lines and $poi_lines point lines into staging"
"$psql" "$SEED_DB_URL" -v ON_ERROR_STOP=1 \
  -c 'set statement_timeout = 0' \
  -c 'truncate staging.osm_lines, staging.boundary_lines, staging.osm_candidates' \
  -c "\copy staging.boundary_lines(doc) from '$work/admin4.geojsonseq' with (format csv, quote e'\x01', delimiter e'\x02')" \
  -c "\copy staging.osm_lines(doc) from '$work/poi.geojsonseq' with (format csv, quote e'\x01', delimiter e'\x02')"

# Apply: one session, so the statement_timeout = 0 set first also covers the long single-transaction
# call on the hosted free tier (the session pooler keeps session settings).
log "Applying the seed"
"$psql" "$SEED_DB_URL" -v ON_ERROR_STOP=1 \
  -c 'set statement_timeout = 0' \
  -c "select * from private.apply_osm_seed('$ts')"
teryt="$(sql 'select count(distinct teryt) from private.voivodeship_parts')"
log "Seeded from OSM data as of $ts: $boundary_lines boundary lines, $poi_lines point lines, $teryt voivodeships, ${SECONDS}s"
