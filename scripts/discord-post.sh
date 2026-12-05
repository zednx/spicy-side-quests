#!/usr/bin/env bash
# Posts a release to Discord through a webhook (CI only).
#   DISCORD_WEBHOOK=<url> scripts/discord-post.sh <title> <release url> <notes.md> [logo url]
# Without DISCORD_WEBHOOK it does nothing. Nobody gets pinged: mentions are switched off.
set -euo pipefail
if [ -z "${DISCORD_WEBHOOK:-}" ]; then
  echo "::warning::Skipping the Discord post: the DISCORD_WEBHOOK secret is not set."
  exit 0
fi
case "$DISCORD_WEBHOOK" in
  https://discord.com/api/webhooks/*|https://discordapp.com/api/webhooks/*) ;;
  *) echo "::error::DISCORD_WEBHOOK doesn't look like a Discord webhook link"; exit 1;;
esac
payload=$(python3 - "$@" <<'PY'
import json, re, sys
title, url, notes = sys.argv[1], sys.argv[2], sys.argv[3]
logo = sys.argv[4] if len(sys.argv) > 4 else None
text = open(notes, encoding="utf-8").read().strip()
# Headings show as bold lines in an embed
text = re.sub(r"^#{1,6}\s*(.+)$", r"**\1**", text, flags=re.M)
if len(text) > 3800:
    text = text[:3800].rsplit("\n", 1)[0] + "\n…"
text += "\n\n[Release notes and download](" + url + ")"
embed = {"title": title, "url": url, "description": text, "color": 0xE8542A}
if logo:
    embed["thumbnail"] = {"url": logo}
body = {"username": title.rsplit(" ", 1)[0], "embeds": [embed], "allowed_mentions": {"parse": []}}
if logo:
    body["avatar_url"] = logo
print(json.dumps(body))
PY
)
curl -fsS --retry 3 -H "Content-Type: application/json" -d "$payload" "$DISCORD_WEBHOOK" >/dev/null
echo "Posted to Discord."
