#!/usr/bin/env bash
# Entrypoint: runs the given command inside nono + Landlock. Fails closed: if nono cannot apply the
# sandbox, it exits non-zero and the command never runs unsandboxed.
# `docker exec` bypasses the entrypoint; prefix the command with `agent-entrypoint` to sandbox it.
set -euo pipefail

INPUT_DIR="${AGENT_INPUT_DIR:-/input}"
WORKSPACE_DIR="${AGENT_WORKSPACE_DIR:-/workspace}"
# OpenCode's managed config, baked into the image; nono has to grant it read-only
OPENCODE_MANAGED_CONFIG_DIR=/etc/opencode

# OpenCode's state, plus ~/.cache for package managers. Not ~/.local/state: nono keeps its own state there.
OPENCODE_DIRS=(
  "$HOME/.local/share/opencode"
  "$HOME/.local/state/opencode"
  "$HOME/.cache"
)
mkdir -p "${OPENCODE_DIRS[@]}"

# OpenCode merges ~/.config/opencode/opencode.json over /etc/opencode (tested: an agent-written file
# added a model). So the folder is read-only inside nono, and rebuilt on every start, before nono runs,
# so nothing the volume kept from earlier runs survives. It holds only the link to the managed rules.
USER_CONFIG_DIR="$HOME/.config/opencode"
rm -rf "$USER_CONFIG_DIR"
mkdir -p "$USER_CONFIG_DIR"
ln -s /etc/opencode/AGENTS.md "$USER_CONFIG_DIR/AGENTS.md"

# Hand-written allow list for the probe and `opencode --version` (slice nono-landlock, see Faking).
# Only OpenCode's own folders under $HOME: nono keeps its state in ~/.local/state/nono and refuses any
# grant that overlaps it. Network stays open to nono; containment is the network policies.
exec nono run \
  --read "$INPUT_DIR" \
  --read "$OPENCODE_MANAGED_CONFIG_DIR" \
  --read "$USER_CONFIG_DIR" \
  --allow "$WORKSPACE_DIR" \
  "${OPENCODE_DIRS[@]/#/--allow=}" \
  --allow /tmp \
  -- "$@"