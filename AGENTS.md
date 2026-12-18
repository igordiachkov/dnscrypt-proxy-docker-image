# Agent Instructions

## Build

```bash
podman build -t dnscrypt-proxy:local .
```

Override the dnscrypt-proxy version (default `2.1.18`):

```bash
podman build --build-arg DNSCRYPT_VERSION=2.1.18 -t dnscrypt-proxy:local .
```

## Test

Tests require a local image. Build it first, then run tests:

```bash
podman build -t dnscrypt-proxy:test .
ENGINE=podman bash test-config.sh
```

`test-config.sh` is engine-agnostic (podman by default, docker fallback, override with `ENGINE`).

## CI

- GitHub Actions: `.github/workflows/build.yml`
- Triggers on push to `master`, tags `v*.*.*`, pull requests and manual dispatch
- Builds and pushes `linux/amd64` + `linux/arm64` to `ghcr.io/igordiachkov/dnscrypt-proxy`
- Image tag logic: `master` → `master` + `latest`, tags → semver (`2.1.18`, `2.1`, `2`), every build → `sha-<short>`
- Uses `GITHUB_TOKEN` for GHCR, gha cache, SBOM and build provenance attestations
- Separate `test` job builds the image with docker and runs `test-config.sh`

## Architecture

- Single Dockerfile builds the Go binary from dnscrypt-proxy source (pinned via `DNSCRYPT_VERSION` build arg, currently `2.1.18`)
- Build stage runs natively on the build host (`$BUILDPLATFORM`) and cross-compiles with `GOOS`/`GOARCH`; `TARGETARCH` defaults to `amd64` for legacy builder fallback
- `docker-entrypoint.sh` generates TOML config at container startup via `envsubst`
- If a user mounts their own `dnscrypt-proxy.toml`, the entrypoint skips generation and uses it directly. Detection: config is treated as generated only when `/etc/dnscrypt-proxy/.generated` contains the SHA-256 of the current config; otherwise the file is treated as user-provided. The template lives in `/usr/share/dnscrypt-proxy/`
- Generated config is copied to `/etc/dnscrypt-proxy/dnscrypt-proxy.toml` (so relative cache/log paths resolve there); on read-only filesystems the entrypoint runs from `/tmp/dnscrypt-proxy.generated.toml` instead
- List variables (`LISTEN_ADDRESSES`, `SERVER_NAMES`, `BOOTSTRAP_RESOLVERS`) accept both comma-separated values and TOML arrays; the entrypoint normalises them. Bare bracketed IPv6 addresses like `[::]:53` are treated as single values.
- `QUERY_LOG_FILE`, `NX_LOG_FILE`, `BLOCKED_NAMES`, `BLOCKED_IPS`, `ALLOWED_NAMES`, `ALLOWED_IPS` are appended as optional TOML sections; `envsubst` cannot do conditionals, so the entrypoint generates them itself
- Generated list files are written to `/etc/dnscrypt-proxy/lists/` when writable, otherwise `/tmp/dnscrypt-proxy/lists/`
- `LOG_FILE` and `PROXY` are injected at the `# @@OPTIONAL_TOP_LEVEL@@` marker (top-level keys must precede TOML tables); injected string values are TOML-quoted
- Config validation runs by default; skip with `SKIP_CONFIG_CHECK=true`
- Passing a non-`dnscrypt-proxy` command (e.g. `cat`, `sh`) runs it after config generation, which the tests rely on

## Key Quirks

- Container runs as `dnscrypt` (UID/GID 1000) and binds to port 53 by default
- Rootless Podman cannot bind port 53 without `--sysctl net.ipv4.ip_unprivileged_port_start=0`; use `LISTEN_ADDRESSES` for a non-privileged port
- `BOOTSTRAP_RESOLVERS` default is `['9.9.9.11:53', '8.8.8.8:53']` and `IGNORE_SYSTEM_DNS` defaults to `true`
- `io.containers.autoupdate` must not be baked into the image (Podman ignores it there); document Quadlet `AutoUpdate=registry` instead
