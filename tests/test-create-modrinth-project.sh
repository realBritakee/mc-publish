#!/usr/bin/env bash
# Checks .github/scripts/create-modrinth-project.sh in dry-run mode (no network, no token).
# Run from the repository root: bash tests/test-create-modrinth-project.sh
# Exits non-zero when any case fails.
set -uo pipefail

script=".github/scripts/create-modrinth-project.sh"
failed=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

printf '<p>A "quoted" body with umlauts: äöü</p>\n' > "$tmp/body.md"
printf '<p>Still has {{ABOUT}}</p>\n' > "$tmp/body-placeholder.md"

run() { # extra env assignments as arguments; stdout goes to $tmp/out, stderr to $tmp/err
  env -i PATH="$PATH" HOME="$HOME" \
    PROJECT_TITLE='My "Mod"' PROJECT_SLUG=my-mod SUMMARY='Short text' BODY_FILE="$tmp/body.md" \
    CATEGORIES='adventure, equipment' CLIENT_SIDE=required SERVER_SIDE=optional LICENSE_ID=MIT DRY_RUN=true \
    "$@" bash "$script" >"$tmp/out" 2>"$tmp/err"
}

expect_ok() { # name
  if [ $? -ne 0 ]; then echo "FAIL $1: $(cat "$tmp/err")"; failed=1; else echo "ok   $1"; fi
}
expect_refused() { # name, text the error must contain
  if run "${@:3}"; then echo "FAIL $1: accepted, should be refused"; failed=1; return; fi
  if ! grep -q "$2" "$tmp/err"; then echo "FAIL $1: wrong error: $(cat "$tmp/err")"; failed=1; return; fi
  echo "ok   $1 refused"
}

run; expect_ok "valid input"
py=$(command -v python3 >/dev/null 2>&1 && python3 -c '' 2>/dev/null && echo python3 || echo python)
check=$("$py" -I -c '
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
ok = (d["title"] == "My \"Mod\"" and d["slug"] == "my-mod" and d["description"] == "Short text"
      and d["categories"] == ["adventure", "equipment"] and d["is_draft"] is True
      and d["project_type"] == "mod" and d["client_side"] == "required" and d["server_side"] == "optional"
      and d["license_id"] == "MIT" and "äöü" in d["body"] and "\"quoted\"" in d["body"])
print("yes" if ok else "no")' "$tmp/out")
if [ "$check" = "yes" ]; then echo "ok   JSON fields (quotes and umlauts kept, draft true)"; else echo "FAIL JSON fields: $(cat "$tmp/out")"; failed=1; fi

expect_refused "placeholder left in body" "placeholders" BODY_FILE="$tmp/body-placeholder.md"
expect_refused "missing body file" "not found" BODY_FILE="$tmp/nope.md"
expect_refused "summary over 256" "256" SUMMARY="$(printf 'x%.0s' $(seq 1 257))"
expect_refused "slug with space" "slug" PROJECT_SLUG="my mod"
expect_refused "slug too short" "slug" PROJECT_SLUG="ab"
expect_refused "bad client_side" "CLIENT_SIDE" CLIENT_SIDE=maybe
expect_refused "bad server_side" "SERVER_SIDE" SERVER_SIDE=maybe
expect_refused "bad project type" "PROJECT_TYPE" PROJECT_TYPE=resourcepack
expect_refused "missing icon file" "icon file" ICON_FILE="$tmp/nope.png"
expect_refused "empty title" "PROJECT_TITLE" PROJECT_TITLE=

# A real send without a token must stop before any network call.
if env -i PATH="$PATH" HOME="$HOME" PROJECT_TITLE=T PROJECT_SLUG=my-mod SUMMARY=S BODY_FILE="$tmp/body.md" \
  CATEGORIES=adventure CLIENT_SIDE=required SERVER_SIDE=required LICENSE_ID=MIT DRY_RUN=false \
  bash "$script" >/dev/null 2>"$tmp/err"; then
  echo "FAIL no token: accepted"; failed=1
elif grep -q "MODRINTH_TOKEN" "$tmp/err"; then echo "ok   no token refused"
else echo "FAIL no token: wrong error: $(cat "$tmp/err")"; failed=1; fi

exit $failed
