#!/usr/bin/env bash
# Installed as `opencode` on PATH. Runs the real OpenCode binary inside nono + Landlock, so the
# server, `opencode attach` and every tool the agent starts are sandboxed. Fails closed: if nono
# cannot apply the sandbox, it exits non-zero and OpenCode never runs unsandboxed.
# `docker exec ... bash` is not sandboxed; start it as `docker exec -it agent-container opencode`.
set -euo pipefail

OPENCODE_BIN=/usr/local/libexec/opencode/opencode
WORKSPACE_DIR="${AGENT_WORKSPACE_DIR:-/workspace}"
# OpenCode's managed config, baked into the image; nono has to grant it read-only
OPENCODE_MANAGED_CONFIG_DIR=/etc/opencode

# The workspace is read-write, except its .git: Landlock grants are recursive and additive, so it
# cannot make a subfolder read-only inside a writable one. The read-only mount comes from Docker
# (see compose.git-readonly.yaml); this check refuses to start without it.
GIT_PATH="$WORKSPACE_DIR/.git"
if [ -e "$GIT_PATH" ] && [ -w "$GIT_PATH" ] && [ "${AGENT_ALLOW_WRITABLE_GIT:-}" != "1" ]; then
  echo "Refusing to start: $GIT_PATH is writable. Mount it read-only (compose.git-readonly.yaml)" >&2
  echo "or set AGENT_ALLOW_WRITABLE_GIT=1 to accept that the agent can change the repository." >&2
  exit 1
fi

# OpenCode's state, plus ~/.cache for package managers. Not ~/.local/state: nono keeps its own state there.
OPENCODE_DIRS=(
  "$HOME/.local/share/opencode"
  "$HOME/.local/state/opencode"
  "$HOME/.cache"
)
mkdir -p "${OPENCODE_DIRS[@]}"

# OpenCode merges ~/.config/opencode/opencode.json over /etc/opencode (tested: an agent-written file
# added a model). So the folder is read-only inside nono, and emptied on every start, before nono runs,
# so nothing the volume kept from earlier runs survives.
USER_CONFIG_DIR="$HOME/.config/opencode"
rm -rf "$USER_CONFIG_DIR"
mkdir -p "$USER_CONFIG_DIR"

# Only OpenCode's own folders under $HOME: nono refuses any grant that overlaps ~/.local/state/nono.
# Network stays open; containment is the container and the OpenRouter-only provider policy.
exec nono run \
  --read-file "$OPENCODE_BIN" \
  --read "$OPENCODE_MANAGED_CONFIG_DIR" \
  --read "$USER_CONFIG_DIR" \
  --allow "$WORKSPACE_DIR" \
  "${OPENCODE_DIRS[@]/#/--allow=}" \
  --allow /tmp \
  -- "$OPENCODE_BIN" "$@"
