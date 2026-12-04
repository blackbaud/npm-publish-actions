#!/usr/bin/env bash
# Writes a placeholder tarball for each approved package (NAME when PUBLISH is true, NAME-types
# when PUBLISH_TYPES is true) to OUT_DIR, so a manual dispatch can validate a new npm trusted
# publisher. The contents are generated here and nothing comes from the repo: a package.json with
# only a name, version, description and repository, and a README. The version is
# 0.0.0-trust.<run number>.<run attempt>, which dist-tag.js publishes under the trust-check
# dist-tag. Writes the version to GITHUB_OUTPUT.
# Environment: NAME, PUBLISH, PUBLISH_TYPES, OUT_DIR, GITHUB_RUN_NUMBER, GITHUB_RUN_ATTEMPT,
# GITHUB_SERVER_URL, GITHUB_REPOSITORY, GITHUB_OUTPUT.
set -euo pipefail
fail() { echo "::error::$*"; exit 1; }

[[ $GITHUB_RUN_NUMBER =~ ^[1-9][0-9]*$ && $GITHUB_RUN_ATTEMPT =~ ^[1-9][0-9]*$ ]] \
  || fail "GITHUB_RUN_NUMBER and GITHUB_RUN_ATTEMPT must be positive integers."
version="0.0.0-trust.$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT"
description="Placeholder that validates this package's npm trusted publisher. Do not install."

names=()
if [[ $PUBLISH == true ]]; then names+=("$NAME"); fi
if [[ $PUBLISH_TYPES == true ]]; then names+=("$NAME-types"); fi
(( ${#names[@]} > 0 )) || fail "Neither publish nor publish-types is true."

mkdir -p "$OUT_DIR"
for pkg in "${names[@]}"; do
  dir=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/trust-check.XXXXXX")
  jq -n --arg name "$pkg" --arg version "$version" --arg description "$description" \
    --arg url "git+$GITHUB_SERVER_URL/$GITHUB_REPOSITORY.git" \
    '{name: $name, version: $version, description: $description,
      repository: {type: "git", url: $url}}' >"$dir/package.json"
  printf '# %s\n\n%s\n' "$pkg" "$description" >"$dir/README.md"
  (cd "$dir" && npm pack --ignore-scripts --loglevel=warn --pack-destination "$OUT_DIR" >/dev/null) \
    || fail "npm pack failed for $pkg."
  echo "Packed placeholder $pkg@$version"
done

echo "version=$version" >>"$GITHUB_OUTPUT"
