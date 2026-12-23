#!/usr/bin/env bash
set -euo pipefail

# Read-only audit only. This script must not contain or run db push, migration
# repair, reset, or database DDL/DML statements.

OUT="audit-output"
mkdir -p "$OUT"
rm -f "$OUT"/*

test -n "${SUPABASE_DB_URL:-}" || {
  echo "Missing SUPABASE_DB_URL"
  exit 1
}

PSQL=(psql "$SUPABASE_DB_URL" -X -v ON_ERROR_STOP=1 -q)

# A local copy of Supabase CLI's migration view is useful corroboration. It only
# reads migration status and does not change remote migration history.
supabase migration list --remote="$SUPABASE_DB_URL" >"$OUT/migration-list.txt"

# Fetch migration ledger metadata and statements. Statements stay in a temporary
# file outside the uploaded artifact so the final report is sanitized.
LEDGER_RAW="$(mktemp)"
"${PSQL[@]}" -tA <<'SQL' >"$LEDGER_RAW"
select coalesce(json_agg(row_to_json(l) order by l.version), '[]'::json)::text
from (
  select t.*
  from supabase_migrations.schema_migrations t
) l;
SQL

# Fetch only catalog metadata. No table rows are queried and no application data
# is included. The result is JSON, suitable for deterministic comparison.
"${PSQL[@]}" -tA <<'SQL' >"$OUT/hosted-schema.json"
select jsonb_pretty(
  jsonb_build_object(
    'schemas', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'name', n.nspname,
        'owner', pg_get_userbyid(n.nspowner)
      ) order by n.nspname), '[]'::jsonb)
      from pg_catalog.pg_namespace n
      where n.nspname not like 'pg_%'
        and n.nspname not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'tables', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', n.nspname,
        'name', c.relname,
        'kind', c.relkind,
        'rls_enabled', c.relrowsecurity,
        'rls_forced', c.relforcerowsecurity,
        'owner', pg_get_userbyid(c.relowner)
      ) order by n.nspname, c.relname), '[]'::jsonb)
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname not like 'pg_%'
        and n.nspname not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
        and c.relkind in ('r','p','v','m','f','S')
    ),
    'columns', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', table_schema,
        'table', table_name,
        'name', column_name,
        'data_type', data_type,
        'udt_name', udt_name,
        'nullable', is_nullable,
        'default', column_default,
        'ordinal', ordinal_position
      ) order by table_schema, table_name, ordinal_position), '[]'::jsonb)
      from information_schema.columns
      where table_schema not like 'pg_%'
        and table_schema not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'constraints', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', n.nspname,
        'table', c.relname,
        'name', con.conname,
        'type', con.contype,
        'definition', pg_get_constraintdef(con.oid, true)
      ) order by n.nspname, c.relname, con.conname), '[]'::jsonb)
      from pg_constraint con
      join pg_class c on c.oid = con.conrelid
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname not like 'pg_%'
        and n.nspname not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'indexes', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', n.nspname,
        'table', tbl.relname,
        'name', idx.relname,
        'unique', idx.indisunique,
        'valid', idx.indisvalid,
        'definition', pg_get_indexdef(idx.indexrelid)
      ) order by n.nspname, tbl.relname, idx.relname), '[]'::jsonb)
      from pg_index i
      join pg_class idx on idx.oid = i.indexrelid
      join pg_class tbl on tbl.oid = i.indrelid
      join pg_namespace n on n.oid = tbl.relnamespace
      where n.nspname not like 'pg_%'
        and n.nspname not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'functions', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', n.nspname,
        'name', p.proname,
        'identity_arguments', pg_get_function_identity_arguments(p.oid),
        'return_type', pg_get_function_result(p.oid),
        'language', l.lanname,
        'security', case when p.prosecdef then 'definer' else 'invoker' end,
        'volatile', case p.provolatile
          when 'i' then 'immutable'
          when 's' then 'stable'
          else 'volatile'
        end,
        'owner', pg_get_userbyid(p.proowner)
      ) order by n.nspname, p.proname, pg_get_function_identity_arguments(p.oid)), '[]'::jsonb)
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
      join pg_language l on l.oid = p.prolang
      where n.nspname not like 'pg_%'
        and n.nspname not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'triggers', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', n.nspname,
        'table', c.relname,
        'name', t.tgname,
        'enabled', t.tgenabled,
        'definition', pg_get_triggerdef(t.oid, true)
      ) order by n.nspname, c.relname, t.tgname), '[]'::jsonb)
      from pg_trigger t
      join pg_class c on c.oid = t.tgrelid
      join pg_namespace n on n.oid = c.relnamespace
      where not t.tgisinternal
        and n.nspname not like 'pg_%'
        and n.nspname not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'policies', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', n.nspname,
        'table', c.relname,
        'name', pol.polname,
        'permissive', pol.polpermissive,
        'roles', (
          select coalesce(jsonb_agg(pg_get_userbyid(r.oid) order by pg_get_userbyid(r.oid)), '[]'::jsonb)
          from unnest(pol.polroles) r(oid)
          join pg_roles r2 on r2.oid = r.oid
        ),
        'command', pol.polcmd,
        'using', pg_get_expr(pol.polqual, pol.polrelid),
        'with_check', pg_get_expr(pol.polwithcheck, pol.polrelid)
      ) order by n.nspname, c.relname, pol.polname), '[]'::jsonb)
      from pg_policy pol
      join pg_class c on c.oid = pol.polrelid
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname not like 'pg_%'
        and n.nspname not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'table_grants', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', table_schema,
        'table', table_name,
        'grantee', grantee,
        'privilege', privilege_type,
        'grantable', is_grantable
      ) order by table_schema, table_name, grantee, privilege_type), '[]'::jsonb)
      from information_schema.table_privileges
      where table_schema not like 'pg_%'
        and table_schema not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'routine_grants', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', specific_schema,
        'routine', routine_name,
        'identity_arguments', routine_name || '(' || coalesce(specific_name, '') || ')',
        'grantee', grantee,
        'privilege', privilege_type,
        'grantable', is_grantable
      ) order by specific_schema, routine_name, grantee, privilege_type), '[]'::jsonb)
      from information_schema.routine_privileges
      where specific_schema not like 'pg_%'
        and specific_schema not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    ),
    'column_grants', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'schema', table_schema,
        'table', table_name,
        'column', column_name,
        'grantee', grantee,
        'privilege', privilege_type,
        'grantable', is_grantable
      ) order by table_schema, table_name, column_name, grantee, privilege_type), '[]'::jsonb)
      from information_schema.column_privileges
      where table_schema not like 'pg_%'
        and table_schema not in (
          'information_schema', 'supabase_migrations', 'graphql', 'graphql_public',
          'pgsodium', 'vault', 'cron', 'net', 'realtime', '_analytics', 'pgbouncer'
        )
    )
  );
SQL

python3 - "$OUT" "$LEDGER_RAW" <<'PY'
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

out = Path(sys.argv[1])
ledger_raw_path = Path(sys.argv[2])


def normalize_sql(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    text = re.sub(r"--[^\n]*", " ", text)
    text = re.sub(r"\s+", " ", text)
    return text.strip().rstrip(";").lower()


def git_history(path):
    commits = subprocess.run(
        ["git", "log", "--follow", "--format=%H", "--", str(path)],
        check=True,
        capture_output=True,
        text=True,
    ).stdout.splitlines()
    blobs = []
    for commit in commits:
        try:
            blob = subprocess.run(
                ["git", "show", f"{commit}:{path.as_posix()}"],
                check=True,
                capture_output=True,
            ).stdout
        except subprocess.CalledProcessError:
            continue
        blobs.append(hashlib.sha256(blob).hexdigest())
    unique_blobs = list(dict.fromkeys(blobs))
    return commits, unique_blobs


def object_refs(sql):
    refs = {"tables": set(), "indexes": set(), "functions": set(),
            "triggers": set(), "policies": set()}
    table = re.compile(
        r"\bcreate\s+(?:unlogged\s+)?table\s+(?:if\s+not\s+exists\s+)?"
        r"(?:public\s*\.\s*)?([a-z_][a-z0-9_]*)",
        re.I,
    )
    index = re.compile(
        r"\bcreate\s+(?:unique\s+)?index\s+(?:if\s+not\s+exists\s+)?"
        r"(?:public\s*\.\s*)?([a-z_][a-z0-9_]*)",
        re.I,
    )
    function = re.compile(
        r"\bcreate\s+(?:or\s+replace\s+)?function\s+"
        r"(?:public\s*\.\s*)?([a-z_][a-z0-9_]*)",
        re.I,
    )
    trigger = re.compile(
        r"\bcreate\s+trigger\s+([a-z_][a-z0-9_]*)",
        re.I,
    )
    policy = re.compile(
        r"\bcreate\s+policy\s+([\"`]\s*[^\"`]+\s*[\"`]|[a-z_][a-z0-9_]*)",
        re.I,
    )
    refs["tables"].update(x.lower() for x in table.findall(sql))
    refs["indexes"].update(x.lower() for x in index.findall(sql))
    refs["functions"].update(x.lower() for x in function.findall(sql))
    refs["triggers"].update(x.lower() for x in trigger.findall(sql))
    for match in policy.findall(sql):
        refs["policies"].add(match.strip().strip("\"`").lower())
    return refs


ledger_raw = json.loads(ledger_raw_path.read_text())
ledger_by_version = {str(row["version"]): row for row in ledger_raw}

ledger_sanitized = []
for version in sorted(ledger_by_version):
    row = ledger_by_version[version]
    ledger_sanitized.append({
        "version": version,
        "name": row.get("name") or "",
        "statement_count": int(row.get("statement_count") or 0),
        "statement_sha256": hashlib.sha256(
            normalize_sql("\n;\n".join(row.get("statements") or [])).encode()
        ).hexdigest(),
    })

repo_files = sorted(Path("supabase/migrations").glob("*.sql"))
repo_versions = {}
for path in repo_files:
    match = re.match(r"^(\d+)_", path.name)
    if match:
        repo_versions[match.group(1)] = path

hosted_schema = json.loads((out / "hosted-schema.json").read_text())
actual_tables = {row["name"].lower() for row in hosted_schema["tables"]}
actual_indexes = {row["name"].lower() for row in hosted_schema["indexes"]}
actual_functions = {row["name"].lower() for row in hosted_schema["functions"]}
actual_triggers = {row["name"].lower() for row in hosted_schema["triggers"]}
actual_policies = {row["name"].lower() for row in hosted_schema["policies"]}

versions = sorted(set(repo_versions) | set(ledger_by_version))
classifications = []
category_counts = {
    "fully_applied": 0,
    "partially_applied": 0,
    "changed": 0,
    "pending": 0,
    "unverifiable": 0,
}

for version in versions:
    path = repo_versions.get(version)
    ledger = ledger_by_version.get(version)
    entry = {
        "version": version,
        "file": path.name if path else "",
        "ledger_present": ledger is not None,
        "status": [],
        "evidence": [],
    }

    if path:
        sql = path.read_text()
        normalized_repo = normalize_sql(sql)
        repo_sha256 = hashlib.sha256(normalized_repo.encode()).hexdigest()
        commits, unique_blobs = git_history(path)
        entry["current_file_sha256"] = hashlib.sha256(sql.encode()).hexdigest()
        entry["normalized_sql_sha256"] = repo_sha256
        entry["repository_blob_count"] = len(unique_blobs)
        entry["repository_modified_after_introduction"] = len(unique_blobs) > 1
        entry["repository_history_commit_count"] = len(commits)

        refs = object_refs(sql)
        expected = {
            "tables": refs["tables"],
            "indexes": refs["indexes"],
            "functions": refs["functions"],
            "triggers": refs["triggers"],
            "policies": refs["policies"],
        }
        actual = {
            "tables": actual_tables,
            "indexes": actual_indexes,
            "functions": actual_functions,
            "triggers": actual_triggers,
            "policies": actual_policies,
        }
        matched = set()
        missing = set()
        ref_count = 0
        for kind, names in expected.items():
            for name in names:
                ref_count += 1
                (matched if name in actual[kind] else missing).add(f"{kind}:{name}")
        entry["schema_object_refs"] = ref_count
        entry["schema_object_matches"] = len(matched)
        entry["missing_object_refs"] = sorted(missing)
    else:
        repo_sha256 = None
        entry["repository_blob_count"] = 0
        entry["repository_modified_after_introduction"] = False
        matched = set()
        missing = set()

    if ledger is not None:
        ledger_statements = ledger.get("statements") or []
        ledger_normalized_sha256 = hashlib.sha256(
            normalize_sql("\n;\n".join(ledger_statements)).encode()
        ).hexdigest()
        entry["ledger_statement_count"] = len(ledger_statements)
        entry["ledger_normalized_sql_sha256"] = ledger_normalized_sha256
        ledger_repo_match = (
            repo_sha256 is not None
            and ledger_normalized_sha256 == repo_sha256
        )
        entry["ledger_statement_match"] = ledger_repo_match

        repository_changed = (
            bool(path)
            and entry["repository_modified_after_introduction"]
        )
        if not ledger_repo_match or repository_changed:
            entry["status"].append("changed")

        if missing:
            entry["status"].append("partially_applied")
            entry["evidence"].append("Ledger version exists, but declared schema objects are missing.")
        elif ledger_repo_match and not repository_changed:
            entry["status"].append("fully_applied")
        else:
            entry["evidence"].append("Ledger version exists; repository or ledger text differs.")
    else:
        if path:
            matches = entry.get("schema_object_matches", 0)
            refs = entry.get("schema_object_refs", 0)
            if refs == 0:
                entry["status"].append("pending")
                entry["evidence"].append("Not in the ledger and no recognizable object refs were found.")
            elif matches == 0:
                entry["status"].append("pending")
                entry["evidence"].append("Not in the ledger and no matching schema objects were found.")
            elif matches < refs:
                entry["status"].append("partially_applied")
                entry["evidence"].append("Not in the ledger, but some migration objects exist.")
            else:
                entry["status"].append("unverifiable")
                entry["evidence"].append(
                    "Not in the ledger, but all recognizable migration objects exist; "
                    "manual/SQL Editor deployment may explain the mismatch."
                )
        else:
            entry["status"].append("unverifiable")
            entry["evidence"].append("Ledger version has no matching repository migration file.")

    if not entry["status"]:
        entry["status"].append("unverifiable")

    for status in entry["status"]:
        if status in category_counts:
            category_counts[status] += 1
    classifications.append(entry)

(out / "ledger-sanitized.json").write_text(json.dumps({
    "ledger": ledger_sanitized,
    "source": "supabase_migrations.schema_migrations",
    "application_records_excluded": True,
}, indent=2))
(out / "migration-classification.json").write_text(json.dumps({
    "repository_migration_count": len(repo_versions),
    "ledger_migration_count": len(ledger_by_version),
    "category_counts": category_counts,
    "migrations": classifications,
}, indent=2))

report = [
    "# Sanitized Supabase migration audit",
    "",
    "This report contains schema metadata only. It contains no application rows, credentials, secrets, or database connection URLs.",
    "",
    f"- Repository migration files: **{len(repo_versions)}**",
    f"- Hosted ledger versions: **{len(ledger_by_version)}**",
    f"- Hosted schemas inspected: **{len(hosted_schema['schemas'])}**",
    f"- Tables/views inspected: **{len(hosted_schema['tables'])}**",
    f"- Columns inspected: **{len(hosted_schema['columns'])}**",
    f"- Constraints inspected: **{len(hosted_schema['constraints'])}**",
    f"- Indexes inspected: **{len(hosted_schema['indexes'])}**",
    f"- Functions inspected: **{len(hosted_schema['functions'])}**",
    f"- Triggers inspected: **{len(hosted_schema['triggers'])}**",
    f"- RLS policies inspected: **{len(hosted_schema['policies'])}**",
    f"- Table/column/routine grants inspected: "
    f"**{len(hosted_schema['table_grants'])}/{len(hosted_schema['column_grants'])}/{len(hosted_schema['routine_grants'])}**",
    "",
    "## Category summary",
    "",
]
for status in ("fully_applied", "partially_applied", "changed", "pending", "unverifiable"):
    report.append(f"- **{status}**: {category_counts[status]}")

report.extend(["", "## Migration classification", "", "| Version | File | Ledger | Status | Repository history | Schema evidence |", "|---|---|---|---|---|---|"])
for entry in classifications:
    status = ", ".join(entry["status"])
    history = (
        f"{entry.get('repository_blob_count', 0)} unique blobs"
        if entry["file"]
        else "No repository file"
    )
    if entry.get("repository_modified_after_introduction"):
        history += "; modified after introduction"
    evidence = "; ".join(entry["evidence"]) or (
        f"{entry.get('schema_object_matches', 0)}/{entry.get('schema_object_refs', 0)} recognizable objects matched"
    )
    report.append(
        f"| {entry['version']} | {entry['file'] or '-'} | "
        f"{'present' if entry['ledger_present'] else 'absent'} | "
        f"{status} | {history} | {evidence} |"
    )

report.extend([
    "",
    "## Interpretation",
    "",
    "- **fully_applied**: hosted ledger entry exists, repository text matches the hosted statement text, repository history has no extra blobs, and declared schema objects are present.",
    "- **changed**: the hosted ledger entry exists but repository text or repository history differs.",
    "- **partially_applied**: only some recognizable objects exist, or the ledger exists but declared objects are missing.",
    "- **pending**: absent from the ledger and no hosted objects indicate prior application.",
    "- **unverifiable**: the ledger and schema evidence are insufficient to prove exact history (for example, SQL Editor deployment or missing repository file).",
    "",
    "## Next step",
    "",
    "Do not reconcile migration history or run db push from this audit. Review `changed`, `partially_applied`, `pending`, and `unverifiable` entries, then approve a new forward-only migration for only the required schema corrections.",
])

(out / "migration-audit-report.md").write_text("\n".join(report) + "\n")

# Append the report to the job summary without exposing credentials or records.
summary = subprocess.run(
    ["bash", "-lc", 'cat "$1" >> "$GITHUB_STEP_SUMMARY"', "_", str(out / "migration-audit-report.md")],
    check=False,
    env=None,
)

ledger_raw_path.unlink(missing_ok=True)
PY
