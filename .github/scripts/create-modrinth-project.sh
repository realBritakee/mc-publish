#!/usr/bin/env bash
# Creates a Modrinth project (as a draft) from the values in the environment.
# Used once by .github/workflows/create-modrinth-project.yml; DRY_RUN=true only prints the JSON.
#
# Needs: PROJECT_TITLE PROJECT_SLUG SUMMARY BODY_FILE CATEGORIES (comma separated)
#        CLIENT_SIDE SERVER_SIDE LICENSE_ID
# Optional: PROJECT_TYPE (default mod), ICON_FILE, DRY_RUN (default false),
#           MODRINTH_TOKEN (required unless DRY_RUN=true)
# The project is always created as a draft: nothing is public until you submit it on modrinth.com.
set -euo pipefail

: "${PROJECT_TITLE:?PROJECT_TITLE is empty}"
: "${PROJECT_SLUG:?PROJECT_SLUG is empty}"
: "${SUMMARY:?SUMMARY is empty}"
: "${BODY_FILE:?BODY_FILE is empty}"
: "${CATEGORIES:?CATEGORIES is empty}"
: "${CLIENT_SIDE:?CLIENT_SIDE is empty}"
: "${SERVER_SIDE:?SERVER_SIDE is empty}"
: "${LICENSE_ID:?LICENSE_ID is empty}"
PROJECT_TYPE="${PROJECT_TYPE:-mod}"
ICON_FILE="${ICON_FILE:-}"
DRY_RUN="${DRY_RUN:-false}"

fail() { echo "Error: $1" >&2; exit 1; }

[ -f "$BODY_FILE" ] || fail "description file '$BODY_FILE' not found"
if grep -q '{{' "$BODY_FILE"; then
  fail "'$BODY_FILE' still contains {{placeholders}}: $(grep -o '{{[A-Z_0-9]*}}' "$BODY_FILE" | sort -u | tr '\n' ' ')"
fi
[ "${#SUMMARY}" -le 256 ] || fail "SUMMARY has ${#SUMMARY} characters, Modrinth allows 256"
[[ "$PROJECT_SLUG" =~ ^[A-Za-z0-9_.+,!@\$\(\)\`\'\"-]{3,64}$ ]] || fail "PROJECT_SLUG '$PROJECT_SLUG' is not a valid Modrinth slug (3-64 characters)"
case "$PROJECT_TYPE" in mod|modpack) ;; *) fail "PROJECT_TYPE must be mod or modpack" ;; esac
case "$CLIENT_SIDE" in required|optional|unsupported) ;; *) fail "CLIENT_SIDE must be required, optional or unsupported" ;; esac
case "$SERVER_SIDE" in required|optional|unsupported) ;; *) fail "SERVER_SIDE must be required, optional or unsupported" ;; esac
if [ -n "$ICON_FILE" ] && [ ! -f "$ICON_FILE" ]; then fail "icon file '$ICON_FILE' not found"; fi

py=""
for candidate in python3 python; do
  if command -v "$candidate" >/dev/null 2>&1 && "$candidate" -c 'import json' >/dev/null 2>&1; then py="$candidate"; break; fi
done
[ -n "$py" ] || fail "python3 is needed to build the JSON"

# Values go in through the environment, never through the command line text, so quotes in a title are safe.
export PROJECT_TYPE
data=$("$py" -I - <<'PY'
import json, os
body = open(os.environ["BODY_FILE"], encoding="utf-8").read()
cats = [c.strip() for c in os.environ["CATEGORIES"].split(",") if c.strip()]
print(json.dumps({
    "project_type": os.environ["PROJECT_TYPE"],
    "slug": os.environ["PROJECT_SLUG"],
    "title": os.environ["PROJECT_TITLE"],
    "description": os.environ["SUMMARY"],
    "body": body,
    "categories": cats,
    "additional_categories": [],
    "client_side": os.environ["CLIENT_SIDE"],
    "server_side": os.environ["SERVER_SIDE"],
    "license_id": os.environ["LICENSE_ID"],
    "is_draft": True,
    "initial_versions": [],
}, ensure_ascii=False))
PY
)

if [ "$DRY_RUN" = "true" ]; then
  echo "$data"
  exit 0
fi

: "${MODRINTH_TOKEN:?MODRINTH_TOKEN is empty (add it as a repository secret)}"

args=(--silent --show-error --write-out '\n%{http_code}' -X POST https://api.modrinth.com/v2/project
  -H "Authorization: $MODRINTH_TOKEN" -H "User-Agent: ${GITHUB_REPOSITORY:-release-template}/create-modrinth-project"
  --form-string "data=$data")
[ -n "$ICON_FILE" ] && args+=(-F "icon=@$ICON_FILE")

response=$(curl "${args[@]}")
status="${response##*$'\n'}"
json="${response%$'\n'*}"

if [ "$status" != "200" ]; then
  echo "Modrinth answered HTTP $status: $json" >&2
  exit 1
fi

id=$("$py" -I -c 'import json,sys; print(json.load(sys.stdin)["id"])' <<<"$json")
echo "Created draft project '$PROJECT_SLUG' with ID $id"
echo "Put this ID into MODRINTH_ID in the release workflow: $id"
echo "Open https://modrinth.com/project/$PROJECT_SLUG/settings to check it and submit it for review."
