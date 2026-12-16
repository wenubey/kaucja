# OSM seed

`tools/seed/seed.sh` fills `public.points` with real return points from OpenStreetMap. It is run by hand,
first against the local stack and then against prod (D-11). CI never downloads OSM data: pgTAP covers the
SQL rules on small fixtures.

## What it does

1. **Preflight.** It checks for osmium, psql and curl, and prints the target host and database name. It
   never prints the connection string. A target other than loopback or a unix socket must use TLS (see
   [TLS](#tls)). It runs `select 1`, then reads the filter values from `public.chains`.
2. **Download.** It downloads `https://download.geofabrik.de/europe/poland/poland-latest.osm.pbf` (about
   2 GB) into `~/.cache/kaucja-seed`. `curl -z` skips the download when the cached copy is current. The
   file is checked against Geofabrik's published `.md5`, and the run stops on a mismatch.
3. **Boundaries.** `osmium tags-filter r/admin_level=4 -t`, then `osmium export` to GeoJSONSeq polygons.
   `-t` strips the tags of the objects pulled in only as references. osmium adds those references
   recursively (every powiat, gmina and parish under a voivodeship). Without `-t` they would be exported
   too: 51k lines and 341 MB instead of 22 lines and 7 MB. The SQL keeps only `boundary=administrative`
   relations with a known `teryt:terc`.
4. **Points.** One `osmium tags-filter` pass keeps:
   - every `brand:wikidata` Q-id of `public.chains`
   - every `brand` and `name` alias of `public.chains`, as written and in lower case, upper case and
     initcap (`Lewiatan`, `lewiatan`, `LEWIATAN`). osmium matches values case-sensitively, so these
     variants let the case-insensitive SQL match decide. Any other mixed-case spelling needs its own
     alias.
   - `vending=*bottle_return` (substring match, so `drinks;bottle_return` is kept)
   - `recycling_type=reverse_vending_machine`

   It exports points and polygons with `@type`/`@id`. `public.chains` is the single source of truth for
   the whitelist (D-24): add a chain or alias there, not in the script.
5. **Load.** It empties the three staging tables and `\copy`s both line files into
   `staging.boundary_lines` and `staging.osm_lines`. It uses CSV with control-character quote and
   delimiter, because text COPY would eat JSON backslashes.
6. **Apply.** It runs one `select * from private.apply_osm_seed('<replication timestamp>')` with
   `statement_timeout = 0` set first in the same session. That one transaction rebuilds the
   voivodeships, builds the candidates, upserts, soft-hides, logs one `private.seed_runs` row and empties
   staging. On any error it rolls back as a whole and leaves staging loaded for inspection.

The script prints the returned row and a summary line: the extract timestamp, both line counts, the number
of voivodeships loaded (16) and the elapsed seconds.

| Column | Meaning |
|---|---|
| `inserted` | new Polish points |
| `updated` | visible points whose name, chain, kind, address, voivodeship or location changed |
| `hidden` | OSM points no longer in the extract; they get `removed_at` and are never deleted (D-12) |
| `restored` | hidden points that are back in OSM |
| `skipped_outside` | candidates outside Poland (the extract's border buffer); never inserted |
| `candidates` | Polish candidates after merging and deduplication |

## Prerequisites

```bash
brew install osmium-tool libpq
export PATH="/opt/homebrew/opt/libpq/bin:$PATH"   # optional: seed.sh falls back to this psql
```

Disk: about 2.2 GB under `~/.cache/kaucja-seed` (the extract plus about 55 MB of filtered files). Set
`SEED_WORK_DIR` to use another folder. Delete the folder to free the space; the next run downloads again.
A run sends about 22 MB of lines to the database. With a cached extract it takes about 45 s against the
local stack; the two osmium passes take most of that time.

## Connection setup (prod)

```bash
cp tools/seed/.env.example tools/seed/.env
chmod 600 tools/seed/.env
```

Fill in `SEED_DB_URL` in `tools/seed/.env`. `.env` is gitignored, so never stage it.

1. Open the Supabase Dashboard and click **Connect**.
2. Choose **Session pooler**: port 5432, user `postgres.<project-ref>`, host
   `aws-1-eu-central-1.pooler.supabase.com`.
3. Put the database password in place of `[YOUR-PASSWORD]`.
4. Append `?sslmode=require` to the string, and keep the single quotes from `.env.example`.

Use the **session pooler**, not the direct host. `db.<project-ref>.supabase.co` is IPv6-only on the free
plan, and this machine has no IPv6, so psql would hang (D-29, Pitfall 9). The session pooler is IPv4 and
supports `\copy`, transactions and session settings. The transaction pooler (port 6543) does not keep
session settings, so do not use it.

The script reads `${SEED_ENV_FILE:-tools/seed/.env}`. **An explicit `SEED_DB_URL` in the environment
overrides the env file**, so a one-off target never falls back to prod by accident.

### TLS

libpq's default, `sslmode=prefer`, falls back to plaintext when anyone on the network path refuses TLS.
On café or hotel Wi-Fi, that would expose the prod password or the session. So seed.sh checks the
target before the first psql call:

- **Loopback or a unix socket** (`127.0.0.1`, `localhost`, `::1`, an empty host or a socket path): no
  check. The local stack runs without TLS.
- **Any other host, with no `sslmode`** in the URL or in `PGSSLMODE`: seed.sh exports
  `PGSSLMODE=require`. An older `.env` without `?sslmode=require` keeps working, over TLS.
- **Any other host, with `sslmode` set to `require`, `verify-ca` or `verify-full`**: used as given.
- **Any other host, with `disable`, `allow`, `prefer` or an unknown value**: the run stops before it
  connects.

The check follows libpq's precedence: a URL parameter beats the environment, `hostaddr` beats `host`,
and a list of hosts counts as remote. `require` encrypts but does not check the server's certificate.
`sslmode=verify-full&sslrootcert=<path>` with the CA certificate from the Supabase Dashboard (Database
settings, SSL) also checks the server's identity. It has not been tried against the pooler yet.

## Local rehearsal

Run this against the local stack (API 55321, DB 55322) before every prod run:

```bash
supabase start            # if it is not running
supabase db reset
SEED_ENV_FILE=/dev/null \
SEED_DB_URL=postgresql://postgres:postgres@127.0.0.1:55322/postgres \
tools/seed/seed.sh
```

`SEED_ENV_FILE=/dev/null` keeps the prod env file out of the run. Check that the first line says
`Target: host 127.0.0.1:55322`. Locally the first run also hides the 4 `seed.sql` fixture points: they have
negative OSM ids that are not in OSM. Prod never has them.

## Prod run

After `supabase db push` has applied every migration to prod:

```bash
tools/seed/seed.sh   # first run: inserts the points
tools/seed/seed.sh   # second run: must print 0 inserted, 0 updated, 0 hidden, 0 restored
```

Before trusting the output, check that the `Target:` line shows the pooler host and database `postgres`.
The second run reuses the cached extract, so it takes only the filter and load time. Geofabrik publishes a
new extract every day. The 0/0/0/0 check holds only when both runs print the same `OSM data as of`
timestamp. If a new extract arrived in between, the second run applies the day's OSM edits; run a third
time. Compare the counts
with the local rehearsal (`01-10-SUMMARY.md`).

## Verification

```sql
select * from private.seed_runs order by id desc limit 2;
select count(*) from public.points where source = 'osm' and removed_at is null;
select voivodeship, count(*) from public.points where removed_at is null group by 1 order by 1;
```

The latest row must be `0 | 0 | 0 | 0` for inserted, updated, hidden and restored, and all 16 voivodeships
must have points. The anon smoke test is a `nearby_points` call for Warszawa (52.2297, 21.0122): it must
return real points, nearest first, with voivodeship `14`.

## Re-seeding later

Run `tools/seed/seed.sh` again at any time. It downloads only when Geofabrik has a newer extract. Points
that left OSM are hidden and points that came back are restored, always with the same id.

## Troubleshooting

**`voivodeship_guard: expected 16 TERYT codes, found N`.** osmium could not assemble at least one
voivodeship relation, for example a coastal one cut by the extract (A5). Nothing was written, and the old
parts are kept. Staging is still loaded, so:

1. Find the missing TERYT code in `select doc->'properties'->>'teryt:terc' from staging.boundary_lines`.
2. Fetch that relation with `curl -o rel.osm https://api.openstreetmap.org/api/0.6/relation/{id}/full`.
   The relation ids are 02 224457, 04 223407, 06 130919, 08 130969, 10 224458, 12 224459, 14 130935,
   16 224460, 18 130957, 20 224461, 22 130975, 24 224462, 26 130914, 28 223408, 30 130971, 32 104401.
3. Export it: `osmium export rel.osm --geometry-types=polygon -a type,id -x print_record_separator=false -f geojsonseq -o rel.geojsonseq`.
4. In one psql session, load it and apply:
   ```sql
   \copy staging.boundary_lines(doc) from 'rel.geojsonseq' with (format csv, quote e'\x01', delimiter e'\x02')
   set statement_timeout = 0;
   select * from private.apply_osm_seed('<replication timestamp printed by seed.sh>');
   ```

**`seed_guard: N candidates for M active OSM points`.** The load has fewer than 80% of the visible OSM
points. This usually means a broken or partial download. Nothing was hidden. Delete the cached extract
(`rm ~/.cache/kaucja-seed/poland-latest.osm.pbf`) and re-run. If OSM really shrank, apply by hand with an
explicit lower ratio, never null. Staging is still loaded after the failure, so in one psql session run
`set statement_timeout = 0;` then `select * from private.apply_osm_seed('<timestamp>', 0.5);`.

**`md5 mismatch`.** The cached extract is partial or Geofabrik published a new one in the middle of the
run. Delete the cached extract and re-run.

**`canceling statement due to statement timeout`.** The hosted free tier limits statement time. seed.sh
already sets `statement_timeout = 0` in the load and apply sessions. When you run
`select * from private.apply_osm_seed(...)` by hand in psql, run `set statement_timeout = 0;` first in the
same session, and connect through the session pooler (port 5432), never the transaction pooler.

**psql hangs on connect.** You are using the direct host. Switch to the session pooler string.

## Licence

Map data © OpenStreetMap contributors, available under the Open Database License (ODbL). The app shows
this attribution on the map and in About from Phase 2 (MAP-08).
