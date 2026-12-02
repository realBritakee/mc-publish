#!/usr/bin/env bash
# Reads a hub release tag <slug>-v<version>[-beta.N|-alpha.N|-test.N] and prints key=value lines
# (the workflow appends them to $GITHUB_OUTPUT). The slug must have a file mods/<slug>.yml.
#   voxy-v1.2.0          slug=voxy  version=1.2.0         publish=true   version_type=release
#   voxy-v1.2.0-beta.1   slug=voxy  version=1.2.0-beta.1  publish=true   version_type=beta
#   voxy-v1.2.0-test.1   slug=voxy  version=1.2.0-test.1  publish=false  version_type=none
# Any other tag exits with an error before anything is uploaded.
# Run from the repository root; MODS_DIR overrides the mods folder (used by the tests).
set -euo pipefail

tag="${1:-}"
mods_dir="${MODS_DIR:-mods}"
pattern='^([a-z0-9]+(-[a-z0-9]+)*)-v([0-9]+\.[0-9]+\.[0-9]+)(-(alpha|beta|test)\.([0-9]+))?$'

if [[ ! "$tag" =~ $pattern ]]; then
  echo "Tag '$tag' is not allowed. Use <slug>-vX.Y.Z, <slug>-vX.Y.Z-beta.N, -alpha.N or -test.N." >&2
  exit 1
fi

slug="${BASH_REMATCH[1]}"
number="${BASH_REMATCH[3]}"
kind="${BASH_REMATCH[5]}"

if [ ! -f "$mods_dir/$slug.yml" ]; then
  echo "Unknown mod '$slug': there is no $mods_dir/$slug.yml. Add that file first." >&2
  exit 1
fi

case "$kind" in
  "")    publish=true;  version_type=release; version="$number" ;;
  beta)  publish=true;  version_type=beta;    version="$number-beta.${BASH_REMATCH[6]}" ;;
  alpha) publish=true;  version_type=alpha;   version="$number-alpha.${BASH_REMATCH[6]}" ;;
  test)  publish=false; version_type=none;    version="$number-test.${BASH_REMATCH[6]}" ;;
esac

echo "slug=$slug"
echo "version=$version"
echo "publish=$publish"
echo "version_type=$version_type"
