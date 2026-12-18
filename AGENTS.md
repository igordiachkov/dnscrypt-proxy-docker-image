# Agent Instructions

## Build
```bash
docker build -t dnscrypt-proxy:local .
```

## Test
Tests require a local image. Build it first, then run tests:
```bash
docker build -t dnscrypt-proxy:test .
bash test-config.sh
```

## CI
- Uses Gitea Actions (`.gitea/workflows/docker-build.yml`), not GitHub Actions
- Triggers on push to `master`/`develop` branches and tags
- Image tag logic: `master` → `latest`, `develop` → `develop`, tags → tag name
- Builds for: `linux/amd64`, `linux/arm64`, `darwin/arm64`
- Pushes to `gitea.lloigor.net/lloigor/dnscrypt-proxy`

## Architecture
- Single Dockerfile builds Go binary from dnscrypt-proxy source (currently pinned to `2.1.16`)
- `docker-entrypoint.sh` generates TOML config at container startup via `envsubst`
- If user mounts their own `dnscrypt-proxy.toml` (without the `.template` file), the entrypoint skips generation and uses it directly
- Config validation runs by default; skip with `SKIP_CONFIG_CHECK=true`

## Key Quirks
- Container runs as `nobody` (UID 1000) and binds to port 53 by default
- Port 53 requires `--cap-add=NET_BIND_SERVICE` or use non-privileged port via `LISTEN_ADDRESSES`
- `BOOTSTRAP_RESOLVERS` default is `['9.9.9.11:53', '8.8.8.8:53']` and `IGNORE_SYSTEM_DNS` defaults to `true`
