# dnscrypt-proxy Docker Image

Docker image for [dnscrypt-proxy](https://github.com/DNSCrypt/dnscrypt-proxy) with configuration via environment variables.

## Quick Start

### Basic Usage

**Option 1: Using port 53 (requires capabilities)**

```bash
docker run --rm -d \
  --name dnscrypt-proxy \
  --cap-add=NET_BIND_SERVICE \
  -p 53:53/udp -p 53:53/tcp \
  -e SERVER_NAMES="['cloudflare', 'google']" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

**Option 2: Using non-privileged port**

```bash
docker run --rm -d \
  --name dnscrypt-proxy \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:5353" \
  -e SERVER_NAMES="['cloudflare', 'google']" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

Then query with: `dig @127.0.0.1 -p 5353 example.com`

### Test DNS Resolution

```bash
dig @127.0.0.1 example.com
```

## Configuration

All configuration is done through environment variables. The container generates the TOML configuration file at startup.

### Required Environment Variables

None - all variables have sensible defaults.

### Common Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `LISTEN_ADDRESSES` | Listen addresses (single address) | `127.0.0.1:53` |
| `SERVER_NAMES` | DNS resolver names | `[]` (auto-select) |
| `REQUIRE_DNSSEC` | Require DNSSEC validation | `true` |
| `REQUIRE_NOLOG` | Require no-logging policy | `true` |
| `CACHE` | Enable DNS caching | `true` |
| `LOG_LEVEL` | Verbosity level (0-6) | `2` |

### Popular Resolver Names

- `cloudflare` - Cloudflare DNS
- `google` - Google DNS
- `quad9` - Quad9 DNS
- `adguard-dns` - AdGuard DNS
- `nextdns` - NextDNS

### Network Configuration

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -e LISTEN_ADDRESSES="0.0.0.0:53" \
  -e FORCE_TCP="false" \
  -e TIMEOUT="5000" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Using Specific Resolvers

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -e SERVER_NAMES="['cloudflare', 'quad9']" \
  -e REQUIRE_DNSSEC="true" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Enable DNS Cache

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -e CACHE="true" \
  -e CACHE_SIZE="8192" \
  -e CACHE_MIN_TTL="3600" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Enable Query Logging

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -v ./logs:/var/log/dnscrypt-proxy \
  -e QUERY_LOG_FILE="/var/log/dnscrypt-proxy/query.log" \
  -e QUERY_LOG_FORMAT="tsv" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Enable Monitoring UI

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -p 8080:8080/tcp \
  -e MONITORING_UI_ENABLED="true" \
  -e MONITORING_UI_LISTEN="0.0.0.0:8080" \
  -e MONITORING_UI_USERNAME="admin" \
  -e MONITORING_UI_PASSWORD="secure_password" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

Then access the UI at `http://localhost:8080`

### Blocking Domains

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -e BLOCKED_NAMES="['*.ads.com', 'tracking.example.com']" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Using DNS-over-HTTPS Only

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -e DNSCRYPT_SERVERS="false" \
  -e DOH_SERVERS="true" \
  -e HTTP3="true" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Force TCP Mode (for Tor)

```bash
docker run --rm -d \
  -p 53:53/tcp \
  -e FORCE_TCP="true" \
  -e PROXY="socks5://127.0.0.1:9050" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

## Complete Environment Variable Reference

### Core Settings

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `LISTEN_ADDRESSES` | string | `127.0.0.1:53` | Listen address (single) |
| `MAX_CLIENTS` | integer | `250` | Max simultaneous connections |
| `SERVER_NAMES` | array | `[]` | Resolver names (auto-select if empty) |

### Server Selection

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `IPV4_SERVERS` | boolean | `true` | Use IPv4 servers |
| `IPV6_SERVERS` | boolean | `false` | Use IPv6 servers |
| `DNSCRYPT_SERVERS` | boolean | `true` | Use DNSCrypt protocol |
| `DOH_SERVERS` | boolean | `true` | Use DNS-over-HTTPS |
| `ODOH_SERVERS` | boolean | `false` | Use Oblivious DoH |
| `REQUIRE_DNSSEC` | boolean | `true` | Require DNSSEC support |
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
| `BOOTSTRAP_RESOLVERS` | array | `[]` | Initial resolvers |
| `IGNORE_SYSTEM_DNS` | boolean | `false` | Don't use system DNS |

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

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `BLOCKED_NAMES` | array | `[]` | Blocked domain patterns |
| `BLOCKED_IPS` | array | `[]` | Blocked IP addresses |
| `ALLOWED_NAMES` | array | `[]` | Allowed domains (bypass blocks) |
| `ALLOWED_IPS` | array | `[]` | Allowed IP addresses |

### Server Sources

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `RESOLVER_LIST_URL` | string | (official list) | Custom resolver list URL |
| `REFRESH_DELAY` | integer | `73` | Cache refresh delay (hours) |

### Monitoring UI

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `MONITORING_UI_ENABLED` | boolean | `false` | Enable web UI |
| `MONITORING_UI_LISTEN` | string | `127.0.0.1:8080` | UI listen address |
| `MONITORING_UI_USERNAME` | string | `admin` | UI username |
| `MONITORING_UI_PASSWORD` | string | `changeme` | UI password |
| `MONITORING_UI_PROMETHEUS` | boolean | `false` | Enable Prometheus metrics |

## Advanced Usage

### Custom Configuration File

Mount your own configuration file to bypass environment variable generation:

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -v ./dnscrypt-proxy.toml:/etc/dnscrypt-proxy/dnscrypt-proxy.toml \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Persistent Cache and Logs

```bash
docker run --rm -d \
  --name dnscrypt-proxy \
  -p 53:53/udp -p 53:53/tcp \
  -v ./cache:/var/cache/dnscrypt-proxy \
  -v ./logs:/var/log/dnscrypt-proxy \
  -e QUERY_LOG_FILE="/var/log/dnscrypt-proxy/query.log" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Docker Compose

```yaml
version: '3.8'

services:
  dnscrypt-proxy:
    image: gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
    container_name: dnscrypt-proxy
    restart: unless-stopped
    ports:
      - "53:53/udp"
      - "53:53/tcp"
    environment:
      - SERVER_NAMES=['cloudflare', 'quad9']
      - REQUIRE_DNSSEC=true
      - CACHE=true
      - CACHE_SIZE=8192
      - LOG_LEVEL=2
    volumes:
      - ./cache:/var/cache/dnscrypt-proxy
      - ./logs:/var/log/dnscrypt-proxy
    healthcheck:
      test: ["CMD", "pgrep", "dnscrypt-proxy"]
      interval: 30s
      timeout: 10s
      retries: 3
```

### Kubernetes

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: dnscrypt-proxy-config
data:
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
        image: gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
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

## Troubleshooting

### Port 53 Permission Denied

If you see `listen udp4 127.0.0.1:53: bind: permission denied`:

**Solution 1: Add NET_BIND_SERVICE capability**
```bash
docker run --rm -d \
  --cap-add=NET_BIND_SERVICE \
  -p 53:53/udp -p 53:53/tcp \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

**Solution 2: Use non-privileged port**
```bash
docker run --rm -d \
  -p 5353:5353/udp -p 5353:5353/tcp \
  -e LISTEN_ADDRESSES="['0.0.0.0:5353']" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

**Solution 3: Use host networking (Linux only)**
```bash
docker run --rm -d \
  --network host \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Check Configuration

```bash
docker run --rm \
  -e SERVER_NAMES="['cloudflare']" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest \
  dnscrypt-proxy -check
```

### View Logs

```bash
docker logs dnscrypt-proxy
```

### Debug Mode

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -e LOG_LEVEL=0 \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

### Skip Configuration Check

```bash
docker run --rm -d \
  -p 53:53/udp -p 53:53/tcp \
  -e SKIP_CONFIG_CHECK="true" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

## Security Considerations

1. **Run as non-root**: The container runs as user `dnscrypt` (UID 1000) by default
2. **Port 53 binding**: Requires `--cap-add=NET_BIND_SERVICE` or use non-privileged port
3. **Read-only root filesystem**: Can be enabled with `--read-only` flag
4. **Drop capabilities**: Add `--cap-drop=ALL --cap-add=NET_BIND_SERVICE` for minimal privileges
5. **Change default passwords**: Always change the monitoring UI password
6. **Use secrets**: For sensitive values, use Docker secrets or Kubernetes secrets

Example with minimal capabilities:

```bash
docker run --rm -d \
  --name dnscrypt-proxy \
  --cap-drop=ALL \
  --cap-add=NET_BIND_SERVICE \
  --read-only \
  --tmpfs /tmp \
  -p 53:53/udp -p 53:53/tcp \
  -e SERVER_NAMES="['cloudflare']" \
  gitea.lloigor.net/lloigor/dnscrypt-proxy:latest
```

## Building Locally

```bash
docker build -t dnscrypt-proxy:local .
```

## License

This Docker image is provided as-is. dnscrypt-proxy is licensed under the ISC license.

## Links

- [dnscrypt-proxy GitHub](https://github.com/DNSCrypt/dnscrypt-proxy)
- [dnscrypt-proxy Documentation](https://dnscrypt.info/doc)
- [Public Resolvers List](https://dnscrypt.info/public-servers)
