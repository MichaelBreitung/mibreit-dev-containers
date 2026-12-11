# Agent Container

A local OpenCode agent image intended for Docker Hub publishing and reuse. It runs next to a dev
container, works on a mounted project, has internet access, and does not ask for confirmation on every
action.

This setup targets hosts where Docker SBX is not available.

## Layout

| File | Purpose |
|---|---|
| `Dockerfile.agents` | Build recipe for `mibreit/mibreit-agent-container` |
| `compose.yaml` | Local test harness for running and iterating the image |
| `opencode-sandboxed.sh` | Entrypoint wrapper that starts OpenCode through nono + Landlock |
| `opencode.json` | OpenCode provider and policy configuration |

## Build and Publish

From the repository root:

```bash
task deploy:build:agents VERSION=X.Y.Z
task deploy:upload:agents VERSION=X.Y.Z
```

The upload task pushes both `X.Y.Z` and `latest` for `mibreit/mibreit-agent-container`.

## Local Test Usage

Run inside this folder:

```bash
docker compose up -d --build
docker exec -it agent-container opencode --version
docker exec -it agent-container opencode attach http://localhost:4096
```

The compose setup keeps a local project mount at `./workspace:/workspace` and persists OpenCode state in
the `opencode-home` volume.

### Environment variables

| Variable | Default | Effect |
|---|---|---|
| `AGENT_IMAGE` | `mibreit/mibreit-agent-container:local` | Image tag used by compose |
| `AGENT_CONTAINER_NAME` | `agent-container` | Container name |
| `OPENCODE_WEB_PORT` | `4096` | Host loopback port for OpenCode serve |
| `OPENCODE_SERVER_PASSWORD` | `open` | Optional basic auth password |
| `OPENROUTER_API_KEY` | empty | OpenRouter API key |
| `OPENROUTER_MODEL` | `anthropic/claude-sonnet-4` | OpenRouter model used by OpenCode |
| `OPENROUTER_URL` | `https://openrouter.ai/api/v1` | OpenRouter base URL |

## Limits

- Network is open.
- Anything under mounted writable paths can be changed or deleted.
- `docker exec ... bash` runs with container limits only.
- Kernel attack surface is shared with Docker Desktop/WSL2.

Sandbox behavior hardening is intentionally deferred to a later pass.
