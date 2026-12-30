# Agent Container

A local OpenCode agent image intended for Docker Hub publishing and reuse. It runs next to a dev
container, works on a mounted project, has internet access, and does not ask for confirmation on every
action.

This setup targets hosts where Docker SBX is not available.

## Layout

| File | Purpose |
|---|---|
| `Dockerfile.agent` | Build recipe for `mibreit/mibreit-agent` |
| `compose.yaml` | Local test harness for running and iterating the image |
| `compose.git-readonly.yaml` | Override that mounts the workspace's `.git` read-only |
| `start-agent.sh` | Loads `.env`, picks the compose files, runs `docker compose up -d` |
| `opencode-sandboxed.sh` | Installed as `opencode`: starts the real binary through nono + Landlock |
| `opencode.json` | OpenCode provider and policy configuration |

## Build and Publish

From the repository root:

```bash
task deploy:build:agent VERSION=X.Y.Z
task deploy:upload:agent VERSION=X.Y.Z
```

The upload task pushes both `X.Y.Z` and `latest` for `mibreit/mibreit-agent`.

## Local Test Usage

Run inside this folder:

```bash
./start-agent.sh --build
docker exec -it agent opencode --server http://localhost:4096
```

`start-agent.sh` reads `.env` (override with `ENV_FILE`), requires `OPENROUTER_API_KEY` and adds
`compose.git-readonly.yaml` when the workspace contains a `.git`. Run `docker compose` directly only
without a `.git` in the workspace, or the wrapper refuses to start.

The compose setup mounts `AGENT_WORKSPACE` (default `./workspace`) at `/workspace` and persists OpenCode
state in the `opencode-home` volume.

If the host port is taken, check for a VS Code port forward of the same port; the dev container's
`portsAttributes` ignores 4096 for that reason.

### Environment variables

| Variable | Default | Effect |
|---|---|---|
| `AGENT_IMAGE` | `mibreit/mibreit-agent:local` | Image tag used by compose |
| `AGENT_CONTAINER_NAME` | `agent` | Container name |
| `AGENT_WORKSPACE` | `./workspace` | Host folder mounted at `/workspace` |
| `AGENT_ALLOW_WRITABLE_GIT` | unset | `1` lets the agent start with a writable `.git` |
| `OPENCODE_WEB_PORT` | `4096` | Host loopback port for OpenCode serve |
| `OPENCODE_SERVER_PASSWORD` | `open` | Basic auth password (user `opencode`). The port is loopback-only, so the weak default is intended for local browser access at `http://localhost:4096` |
| `OPENROUTER_API_KEY` | empty | OpenRouter API key |
| `OPENROUTER_MODEL` | `z-ai/glm-5.4` | OpenRouter model used by OpenCode |
| `OPENROUTER_URL` | `https://openrouter.ai/api/v1` | OpenRouter base URL |

## Sandbox

Container: non-root user (uid 1000, no sudo), all capabilities dropped, `no-new-privileges`, read-only root
filesystem, default seccomp profile, PID and memory limits, port published on host loopback only.

Inside it, `opencode` always runs under nono + Landlock (the real binary is not on `PATH`; if nono cannot
apply the sandbox, nothing starts). The server, `opencode --server` and every tool the agent runs inherit it:

- `/workspace`: read-write.
- `/workspace/.git`, if present: read-only. Landlock grants are recursive, so a read-only folder inside a
  writable one cannot be expressed with them; Docker enforces it with a `:ro` bind mount and the wrapper
  refuses to start if `.git` is writable. The agent edits files, commit and push from outside. Mount your own
  project the same way: `-v /path/to/project/.git:/workspace/.git:ro`.
- OpenCode's own state folders and `/tmp`: read-write. `/etc/opencode` (managed config): read-only.
- Toolchains (`/usr/local/{nvm,go,cargo,rustup}`): read-only, so the agent can build but not change them.
  Go, cargo and npm caches live in `~/.cache`, which is read-write.

## Limits

- Network is open. The OpenRouter key is readable by the agent: use a budget-limited key.
- Anything else under `/workspace` can be changed or deleted, including `.devcontainer/` and Taskfiles when the
  workspace is a shared project.
-- `docker exec ... bash` is not sandboxed by nono, only by the container limits. Use `docker exec -it agent opencode --server http://localhost:4096`.
- Landlock needs a kernel with it: Docker Desktop on Windows 10 with WSL2 (kernel 5.15) gives Landlock V1, file
  rules only. Newer kernels add network and scoping rules, which this image does not use.
- The kernel is shared with Docker Desktop/WSL2: this is container isolation, not a VM.
