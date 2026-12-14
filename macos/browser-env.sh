#!/usr/bin/env bash
# browser-env.sh: a login item that gives $BROWSER to apps no shell starts.
#
# Fish sets $BROWSER for terminals. An app started from the Dock gets launchd's
# environment instead, so an agent sets it there at every login. It sets nothing on
# a machine without `identity`. Apps already running keep their old environment.
#
# Idempotent; ./install runs it. To undo:
#   launchctl bootout gui/$(id -u)/com.kernvex.browser-env
#   rm ~/Library/LaunchAgents/com.kernvex.browser-env.plist
#   launchctl unsetenv BROWSER
set -euo pipefail
[ "$(uname)" = Darwin ] || exit 0

label=com.kernvex.browser-env
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dest="$HOME/Library/LaunchAgents/$label.plist"

mkdir -p "$HOME/Library/LaunchAgents"
# Copied, not linked: the agent must not depend on this checkout staying put.
install -m 644 "$here/$label.plist" "$dest"
launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
# bootout returns before the old agent is gone, and bootstrap fails until it is.
for attempt in 1 2 3 4 5; do
  launchctl bootstrap "gui/$(id -u)" "$dest" 2>/dev/null && break
  [ "$attempt" -lt 5 ] || { echo "could not load $dest" >&2; exit 1; }
  sleep 1
done
echo "login item: $label"
