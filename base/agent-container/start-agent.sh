#!/usr/bin/env bash
# Starts the agent container with the variables from an .env file.
# Usage: ./start-agent.sh [docker compose up options, e.g. --build]
# ENV_FILE overrides the default location, the .env in this folder.
# If the workspace has a .git, it is mounted read-only (compose.git-readonly.yaml).
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

ENV_FILE="${ENV_FILE:-.env}"

if [ ! -f "$ENV_FILE" ]; then
  echo "Env file not found: $ENV_FILE" >&2
  exit 1
fi

set -a
# tr removes Windows line endings, which would end up inside the values
. <(tr -d '\r' < "$ENV_FILE")
set +a

: "${OPENROUTER_API_KEY:?OPENROUTER_API_KEY is not set in $ENV_FILE}"
export OPENROUTER_URL="${OPENROUTER_URL:-${OPENROUTER_BASE_URL:-https://openrouter.ai/api/v1}}"

compose_files=(-f compose.yaml)
if [ -e "${AGENT_WORKSPACE:-./workspace}/.git" ]; then
  compose_files+=(-f compose.git-readonly.yaml)
fi

docker compose "${compose_files[@]}" up -d "$@"
