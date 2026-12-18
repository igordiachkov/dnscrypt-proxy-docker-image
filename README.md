# dnscrypt-proxy Docker Image

[![Build and push](https://github.com/igordiachkov/dnscrypt-proxy-docker-image/actions/workflows/build.yml/badge.svg)](https://github.com/igordiachkov/dnscrypt-proxy-docker-image/actions/workflows/build.yml)

Container image for [dnscrypt-proxy](https://github.com/DNSCrypt/dnscrypt-proxy) with configuration via environment variables.

Images are published to GHCR: `ghcr.io/igordiachkov/dnscrypt-proxy`.

- Multi-arch: `linux/amd64`, `linux/arm64`
- Runs as unprivileged user `dnscrypt` (UID/GID 1000)
- Configuration is generated from environment variables at startup
- SBOM and build provenance attestations are attached to published images

## Quick Start

### Option 1: non-privileged port (recommended, works rootless)

```bash
podman run --rm -d \
  --name dnscrypt-proxy \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e SERVER_NAMES="['cloudflare', 'google']" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

Then query with: `dig @127.0.0.1 -p 5353 example.com`

### Option 2: port 53

Rootless Podman cannot bind ports below 1024 by default. Either allow it for the container:

```bash
podman run --rm -d \
  --name dnscrypt-proxy \
  --sysctl net.ipv4.ip_unprivileged_port_start=0 \
  -p 53:53/udp -p 53:53/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:53" \
  -e SERVER_NAMES="['cloudflare', 'google']" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

or run as root (rootful Podman), where port 53 is allowed out of the box.

Then query with: `dig @127.0.0.1 example.com`

## Image Tags

| Tag | Source |
|-----|--------|
| `latest` | latest commit on `master` |
| `master` | latest commit on `master` |
| `sha-<short>` | every build |
| `2.1.18`, `2.1`, `2` | git tags `v2.1.18` and newer |

Images are signed with build provenance attestations (public repositories only). Verify with:

```bash
gh attestation verify oci://ghcr.io/igordiachkov/dnscrypt-proxy:latest --repo igordiachkov/dnscrypt-proxy-docker-image
```

## Configuration

All configuration is done through environment variables. The container generates the TOML configuration file at startup.

### Required Environment Variables

None - all variables have sensible defaults.

### Common Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `LISTEN_ADDRESSES` | Listen addresses, comma-separated or TOML array | `127.0.0.1:53` |
| `SERVER_NAMES` | DNS resolver names, comma-separated or TOML array | `[]` (auto-select) |
| `REQUIRE_DNSSEC` | Require DNSSEC validation | `false` |
| `REQUIRE_NOLOG` | Require no-logging policy | `true` |
| `CACHE` | Enable DNS caching | `true` |
| `LOG_LEVEL` | Verbosity level (0-6) | `2` |

Lists accept both forms: `SERVER_NAMES="cloudflare,google"` and `SERVER_NAMES="['cloudflare', 'google']"` are equivalent.

### Popular Resolver Names

- `cloudflare` - Cloudflare DNS
- `google` - Google DNS
- `quad9` - Quad9 DNS
- `adguard-dns` - AdGuard DNS
- `nextdns` - NextDNS

### Network Configuration

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e FORCE_TCP="false" \
  -e TIMEOUT="5000" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

Multiple listen addresses:

```bash
-e LISTEN_ADDRESSES="127.0.0.1:53,[::1]:53"
```

### Using Specific Resolvers

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e SERVER_NAMES="cloudflare,quad9" \
  -e REQUIRE_DNSSEC="true" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

### Enable DNS Cache

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e CACHE="true" \
  -e CACHE_SIZE="8192" \
  -e CACHE_MIN_TTL="3600" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

### Enable Query Logging

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -v ./logs:/var/log/dnscrypt-proxy:Z \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e QUERY_LOG_FILE="/var/log/dnscrypt-proxy/query.log" \
  -e QUERY_LOG_FORMAT="tsv" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

The same works for `NX_LOG_FILE`/`NX_LOG_FORMAT` (queries for nonexistent zones) and `LOG_FILE` (application log).

### Enable Monitoring UI

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -p 8080:8080/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e MONITORING_UI_ENABLED="true" \
  -e MONITORING_UI_LISTEN="0.0.0.0:8080" \
  -e MONITORING_UI_USERNAME="admin" \
  -e MONITORING_UI_PASSWORD="change-me" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

Then access the UI at `http://localhost:8080`. If both username and password are empty, the UI has no authentication.

### Blocking Domains

List values are written to files inside `/etc/dnscrypt-proxy/` and referenced from the generated configuration:

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e BLOCKED_NAMES="*.ads.com,tracking.example.com" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

`BLOCKED_IPS`, `ALLOWED_NAMES` and `ALLOWED_IPS` work the same way.

### Using DNS-over-HTTPS Only

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e DNSCRYPT_SERVERS="false" \
  -e DOH_SERVERS="true" \
  -e HTTP3="true" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

### Force TCP Mode (for Tor)

```bash
podman run --rm -d \
  -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e FORCE_TCP="true" \
  -e PROXY="socks5://127.0.0.1:9050" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

## Complete Environment Variable Reference

### Core Settings

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `LISTEN_ADDRESSES` | list | `127.0.0.1:53` | Listen addresses |
| `MAX_CLIENTS` | integer | `250` | Max simultaneous connections |
| `SERVER_NAMES` | list | `[]` | Resolver names (auto-select if empty) |

### Server Selection

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `IPV4_SERVERS` | boolean | `true` | Use IPv4 servers |
| `IPV6_SERVERS` | boolean | `false` | Use IPv6 servers |
| `DNSCRYPT_SERVERS` | boolean | `true` | Use DNSCrypt protocol |
| `DOH_SERVERS` | boolean | `true` | Use DNS-over-HTTPS |
| `ODOH_SERVERS` | boolean | `false` | Use Oblivious DoH |
| `REQUIRE_DNSSEC` | boolean | `false` | Require DNSSEC support |
| `REQUIRE_NOLOG` | boolean | `true` | Require no-logging policy |
| `REQUIRE_NOFILTER` | boolean | `true` | Require no server-side filtering |

### Network Settings

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `FORCE_TCP` | boolean | `false` | Force TCP mode |
| `HTTP3` | boolean | `false` | Enable HTTP/3 (QUIC) |
| `HTTP3_PROBE` | boolean | `false` | Try HTTP/3 first |
| `TIMEOUT` | integer | `5000` | Query timeout (ms) |
| `KEEPALIVE` | integer | `30` | HTTP keepalive (seconds) |
| `PROXY` | string | - | SOCKS proxy URL |
| `BOOTSTRAP_RESOLVERS` | list | `['9.9.9.11:53', '8.8.8.8:53']` | Initial resolvers |
| `IGNORE_SYSTEM_DNS` | boolean | `true` | Don't use system DNS |

### Load Balancing

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `LB_STRATEGY` | string | `wp2` | Strategy: `wp2`, `p2`, `ph`, `first`, `random` |
| `LB_ESTIMATOR` | boolean | `true` | Enable latency estimator |

### Cache Settings

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `CACHE` | boolean | `true` | Enable DNS caching |
| `CACHE_SIZE` | integer | `4096` | Cache size (entries) |
| `CACHE_MIN_TTL` | integer | `2400` | Minimum TTL (seconds) |
| `CACHE_MAX_TTL` | integer | `86400` | Maximum TTL (seconds) |
| `CACHE_NEG_MIN_TTL` | integer | `60` | Minimum negative TTL |
| `CACHE_NEG_MAX_TTL` | integer | `600` | Maximum negative TTL |

### Logging

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `LOG_LEVEL` | integer | `2` | Verbosity (0-6, 0=verbose) |
| `LOG_FILE` | string | - | Log file path |
| `USE_SYSLOG` | boolean | `false` | Use syslog |
| `LOG_FILES_MAX_SIZE` | integer | `10` | Max log size (MB) |
| `LOG_FILES_MAX_AGE` | integer | `7` | Days to keep logs |
| `LOG_FILES_MAX_BACKUPS` | integer | `1` | Max backup files |

### Query Logging

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `QUERY_LOG_FILE` | string | - | Query log file path |
| `QUERY_LOG_FORMAT` | string | `tsv` | Format: `tsv` or `ltsv` |
| `NX_LOG_FILE` | string | - | NX domain log file |
| `NX_LOG_FORMAT` | string | `tsv` | Format: `tsv` or `ltsv` |

### Blocking

List values are written to files in `/etc/dnscrypt-proxy/`:

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `BLOCKED_NAMES` | list | - | Blocked domain patterns |
| `BLOCKED_IPS` | list | - | Blocked IP addresses |
| `ALLOWED_NAMES` | list | - | Allowed domains (bypass blocks) |
| `ALLOWED_IPS` | list | - | Allowed IP addresses |

### Server Sources

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `RESOLVER_LIST_URL` | string | (official list) | Custom resolver list URL |
| `REFRESH_DELAY` | integer | `73` | Cache refresh delay (hours, 24-168) |

### Monitoring UI

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `MONITORING_UI_ENABLED` | boolean | `false` | Enable web UI |
| `MONITORING_UI_LISTEN` | string | `127.0.0.1:8080` | UI listen address |
| `MONITORING_UI_USERNAME` | string | (empty) | UI username |
| `MONITORING_UI_PASSWORD` | string | (empty) | UI password |
| `MONITORING_UI_PROMETHEUS` | boolean | `true` | Enable Prometheus metrics |

### Other

| Variable | Default | Description |
|----------|---------|-------------|
| `SKIP_CONFIG_CHECK` | `false` | Skip `dnscrypt-proxy -check` at startup |

## Advanced Usage

### Custom Configuration File

Mount your own configuration file to bypass environment variable generation:

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -v ./dnscrypt-proxy.toml:/etc/dnscrypt-proxy/dnscrypt-proxy.toml:ro,Z \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

### Persistent Cache and Logs

```bash
podman run --rm -d \
  --name dnscrypt-proxy \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -v ./cache:/var/cache/dnscrypt-proxy:Z \
  -v ./logs:/var/log/dnscrypt-proxy:Z \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e QUERY_LOG_FILE="/var/log/dnscrypt-proxy/query.log" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

The container runs as UID 1000. With rootless Podman add `--userns=keep-id` (or the `:U` volume option) so that mounted directories are writable by the container user:

```bash
podman run --rm -d \
  --userns=keep-id \
  -v ./logs:/var/log/dnscrypt-proxy:Z \
  ...
```

### Podman Compose

```yaml
version: '3.8'

services:
  dnscrypt-proxy:
    image: ghcr.io/igordiachkov/dnscrypt-proxy:latest
    container_name: dnscrypt-proxy
    restart: unless-stopped
    ports:
      - "5353:5353/udp"
      - "5353:5353/tcp"
    environment:
      - LISTEN_ADDRESSES=0.0.0.0:5353
      - SERVER_NAMES=['cloudflare', 'quad9']
      - REQUIRE_DNSSEC=true
      - CACHE=true
      - CACHE_SIZE=8192
      - LOG_LEVEL=2
    volumes:
      - ./cache:/var/cache/dnscrypt-proxy:Z
      - ./logs:/var/log/dnscrypt-proxy:Z
    healthcheck:
      test: ["CMD", "pgrep", "dnscrypt-proxy"]
      interval: 30s
      timeout: 10s
      retries: 3
```

Run with `podman-compose up -d` (or `podman compose up -d`).

### Quadlet (systemd, Podman 4.4+)

Save as `~/.config/containers/systemd/dnscrypt-proxy.container`:

```ini
[Unit]
Description=dnscrypt-proxy
After=network-online.target

[Container]
Image=ghcr.io/igordiachkov/dnscrypt-proxy:latest
ContainerName=dnscrypt-proxy
PublishPort=5353:5353/udp
PublishPort=5353:5353/tcp
Environment=LISTEN_ADDRESSES=0.0.0.0:5353
Environment=SERVER_NAMES=['cloudflare', 'quad9']
AutoUpdate=registry

[Service]
Restart=always

[Install]
WantedBy=default.target
```

Then:

```bash
systemctl --user daemon-reload
systemctl --user start dnscrypt-proxy
systemctl --user enable dnscrypt-proxy
```

The `AutoUpdate=registry` Quadlet option makes systemd run `podman auto-update` for this container; you can also label a container from the command line with `--label io.containers.autoupdate=registry` (Podman ignores this label when it is baked into an image).

### Kubernetes

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: dnscrypt-proxy-config
data:
  LISTEN_ADDRESSES: "0.0.0.0:53"
  SERVER_NAMES: "['cloudflare', 'quad9']"
  REQUIRE_DNSSEC: "true"
  CACHE: "true"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: dnscrypt-proxy
spec:
  replicas: 2
  selector:
    matchLabels:
      app: dnscrypt-proxy
  template:
    metadata:
      labels:
        app: dnscrypt-proxy
    spec:
      containers:
      - name: dnscrypt-proxy
        image: ghcr.io/igordiachkov/dnscrypt-proxy:latest
        ports:
        - containerPort: 53
          protocol: UDP
        - containerPort: 53
          protocol: TCP
        envFrom:
        - configMapRef:
            name: dnscrypt-proxy-config
        resources:
          requests:
            memory: "32Mi"
            cpu: "50m"
          limits:
            memory: "64Mi"
            cpu: "100m"
        securityContext:
          runAsNonRoot: true
          runAsUser: 1000
```

## Podman Notes

| Topic | Details |
|-------|---------|
| Rootless port 53 | `--sysctl net.ipv4.ip_unprivileged_port_start=0`, or use port 5353 |
| Volume permissions | Add `--userns=keep-id` or the `:U` volume option so UID 1000 can write |
| SELinux | Use the `:Z` volume suffix on SELinux-enabled systems |
| Healthchecks | Podman does not restart containers based on health status; use systemd/Quadlet `Restart=always` |
| Auto-update | Use Quadlet `AutoUpdate=registry` or `podman run --label io.containers.autoupdate=registry`, then `podman auto-update` |
| GHCR login | `podman login ghcr.io -u <github-user> -p <token>` (token needs `read:packages`) |
| Multi-arch locally | `podman build --arch arm64` needs `qemu-user-static`/binfmt registered |

## Troubleshooting

### Port 53 Permission Denied

Rootless Podman cannot bind low ports:

```bash
podman run --rm -d \
  --sysctl net.ipv4.ip_unprivileged_port_start=0 \
  -p 53:53/udp -p 53:53/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:53" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

Or use a non-privileged port (see Quick Start).

### Check Configuration

The generated configuration is validated at startup. To inspect it:

```bash
podman run --rm \
  -e SERVER_NAMES="['cloudflare']" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest \
  cat /tmp/dnscrypt-proxy.generated.toml
```

To validate it explicitly:

```bash
podman run --rm \
  -e SERVER_NAMES="['cloudflare']" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest \
  dnscrypt-proxy -check
```

### View Logs

```bash
podman logs dnscrypt-proxy
```

### Debug Mode

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e LOG_LEVEL=0 \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

### Skip Configuration Check

```bash
podman run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e SKIP_CONFIG_CHECK="true" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

## Security Considerations

1. **Run as non-root**: the container runs as user `dnscrypt` (UID/GID 1000)
2. **Port 53 binding**: requires rootful Podman or `net.ipv4.ip_unprivileged_port_start=0` for rootless; otherwise use a non-privileged port
3. **Read-only root filesystem**: can be enabled with `--read-only --tmpfs /tmp`
4. **Capabilities**: with rootful Podman use `--cap-drop=ALL --cap-add=NET_BIND_SERVICE`
5. **Change default passwords**: set `MONITORING_UI_USERNAME`/`MONITORING_UI_PASSWORD` when enabling the UI
6. **Use secrets**: for sensitive values, use Podman secrets or Kubernetes secrets

Example with minimal capabilities (rootful Podman):

```bash
podman run --rm -d \
  --name dnscrypt-proxy \
  --cap-drop=ALL \
  --cap-add=NET_BIND_SERVICE \
  --read-only \
  --tmpfs /tmp \
  -p 53:53/udp -p 53:53/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:53" \
  -e SERVER_NAMES="['cloudflare']" \
  ghcr.io/igordiachkov/dnscrypt-proxy:latest
```

## Building Locally

```bash
podman build -t dnscrypt-proxy:local .
```

Override the bundled dnscrypt-proxy version:

```bash
podman build --build-arg DNSCRYPT_VERSION=2.1.18 -t dnscrypt-proxy:local .
```

Build for another architecture (requires binfmt/qemu):

```bash
podman build --arch arm64 -t dnscrypt-proxy:local .
```

## Testing

```bash
podman build -t dnscrypt-proxy:test .
ENGINE=podman bash test-config.sh
```

The test script is engine-agnostic: it uses `podman` when available and falls back to `docker`, or you can set `ENGINE` explicitly.

## CI

GitHub Actions workflow `.github/workflows/build.yml`:

- builds `linux/amd64` and `linux/arm64` images on every push and pull request
- pushes to `ghcr.io/igordiachkov/dnscrypt-proxy` on pushes to `master` and on `v*.*.*` tags
- generates semver tags, `latest`, branch and `sha-` tags
- attaches SBOM and build provenance attestations
- runs the configuration smoke tests

## License

This project is licensed under the ISC license, see [LICENSE](LICENSE). dnscrypt-proxy itself is licensed under the ISC license.

## Links

- [dnscrypt-proxy GitHub](https://github.com/DNSCrypt/dnscrypt-proxy)
- [dnscrypt-proxy Documentation](https://dnscrypt.info/doc)
- [Public Resolvers List](https://dnscrypt.info/public-servers)
