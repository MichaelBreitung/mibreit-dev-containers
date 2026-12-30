# Add Squid egress proxy to the agent-container compose example

**Priority:** Low

## Background

The agent container has open outbound network access. Anything the agent can read, including the workspace and the OpenRouter key, can be sent anywhere, and it can download arbitrary tools. Removing binaries such as `curl` does not prevent this, because `python3`, `git`, `node` and `cargo` can all make network requests. The compose example should show a reusable way to restrict egress to an allowlist, so projects can copy it instead of designing it again.

## Affected Areas

| Area | Role | Impact |
|---|---|---|
| `base/agent-container/compose.yaml` | Defines the agent service and its network | Agent must move to an internal-only network and route traffic through the proxy |
| `base/agent-container/` (new Squid config and compose file for the proxy) | Squid allowlist of destination domains | New files; allowlist is the part projects edit |
| `base/agent-container/start-agent.sh` | Picks the compose files | Must include the proxy setup by default or through an opt-in flag |
| `base/agent-container/Dockerfile.agent` | Image environment | Proxy environment variables for git, npm, cargo and go |
| `base/agent-container/README.md` | Usage and Limits documentation | The "Network is open" limit and the setup instructions change |

## Acceptance criteria

- [ ] The agent container is attached only to an `internal` network and cannot reach the internet directly.
- [ ] A Squid container is attached to both the internal network and an external network, and is the agent's only route out.
- [ ] The allowlist covers at least OpenRouter, the GitHub hosts used by git, the npm registry, the crates.io index and download hosts, and the Go module proxy, and is kept in one clearly marked file.
- [ ] A request to a host not on the allowlist fails from inside the agent container; a request to an allowed host succeeds.
- [ ] The OpenCode web UI on the host's loopback port remains reachable, for example through a small forwarder, and is still not exposed to the network.
- [ ] `git`, `npm install`, `cargo build` and `go build` work through the proxy.
- [ ] Squid runs with a read-only filesystem and dropped capabilities, in line with the agent container's hardening.
- [ ] `README.md` documents how to reuse the setup in another project and how to extend the allowlist, and the "Network is open" limit is updated.

## Notes

- HTTPS is filtered by hostname through `CONNECT`, without decrypting traffic, so no CA needs to be installed in the agent.
- Setting proxy environment variables alone is not enforcement. The internal network is what enforces it.
- Out of scope: TLS inspection, per-path filtering, and filtering at the Landlock level.
- Check whether OpenCode's own web fetch honours the proxy variables, and record the result.
- Decide whether the proxy is on by default or opt-in, and record the decision in `README.md`.
