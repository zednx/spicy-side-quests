#!/usr/bin/env bash
# Uploads the addon zip to CurseForge. Used by the release workflow.
# Usage: scripts/curseforge-upload.sh <zip> <version> <notes.md>
# Env:   CF_API_KEY        CurseForge API token (GitHub secret)
#        CF_PROJECT_ID     CurseForge project id
#        CF_GAME_VERSIONS  optional comma-separated game version ids, to override auto-detection
set -euo pipefail
zip="$1"; version="$2"; notes="$3"
api="${CF_API_URL:-https://wow.curseforge.com/api}" # override only for testing
auth=(-H "X-Api-Token: ${CF_API_KEY}")

if [ -n "${CF_GAME_VERSIONS:-}" ]; then
  ids=$(jq -cn --arg v "$CF_GAME_VERSIONS" '$v | split(",") | map(tonumber)')
else
  # Find CurseForge's "WoW Forever" game-version type, then the version matching the .toc's
  # Interface (16001 -> "1.60.1"). Not just the newest: that can be a PTR the live game can't load.
  toc=$(ls "$(dirname "$0")"/../*/*.toc | head -1)
  iface=$(sed -n 's/^## Interface: *\([0-9]*\).*/\1/p' "$toc" | head -1)
  want="$((iface / 10000)).$((iface / 100 % 100)).$((iface % 100))"
  types=$(curl -fsS "${auth[@]}" "$api/game/version-types")
  type_id=$(jq -r '[.[] | select((.name + " " + .slug) | test("forever"; "i"))][0].id // empty' <<<"$types")
  if [ -z "$type_id" ]; then
    echo "::error::No WoW Forever game-version type found on CurseForge. Available types:"
    jq -r '.[] | "  \(.id)  \(.name) (\(.slug))"' <<<"$types"
    echo "Set the repo variable CF_GAME_VERSIONS to the right version id(s) and re-run."
    exit 1
  fi
  versions=$(curl -fsS "${auth[@]}" "$api/game/versions")
  mine=$(jq -c --argjson t "$type_id" '[.[] | select(.gameVersionTypeID == $t)]' <<<"$versions")
  ids=$(jq -c --arg w "$want" '[.[] | select(.name == $w) | .id]' <<<"$mine")
  if [ "$ids" = "[]" ]; then
    echo "::error::No WoW Forever game version named $want (Interface $iface in $toc) on CurseForge. Available:"
    jq -r 'sort_by(.id) | .[] | "  \(.id)  \(.name)"' <<<"$mine"
    echo "Fix the .toc's Interface, or set the repo variable CF_GAME_VERSIONS to the right id(s), and re-run."
    exit 1
  fi
  echo "Using WoW Forever game version $want: $ids"
fi

metadata=$(jq -cn \
  --arg name "Spicy Side Quests v$version" \
  --rawfile changelog "$notes" \
  --argjson gameVersions "$ids" \
  '{displayName: $name, changelog: $changelog, changelogType: "markdown", gameVersions: $gameVersions, releaseType: "release"}')

curl -fsS "${auth[@]}" \
  --form-string "metadata=$metadata" \
  -F "file=@$zip" \
  "$api/projects/${CF_PROJECT_ID}/upload-file"
echo
echo "Uploaded $zip to CurseForge project $CF_PROJECT_ID"
