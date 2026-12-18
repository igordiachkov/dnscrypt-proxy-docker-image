#!/usr/bin/env bash
# Smoke tests for the dnscrypt-proxy image configuration generation.
#
# Usage:
#   bash test-config.sh                              # build and test with podman (or docker)
#   ENGINE=podman bash test-config.sh                # force a container engine
#   IMAGE=dnscrypt-proxy:test SKIP_BUILD=true bash test-config.sh   # test an existing image

set -euo pipefail

if [ -z "${ENGINE:-}" ]; then
    if command -v podman >/dev/null 2>&1; then
        ENGINE=podman
    elif command -v docker >/dev/null 2>&1; then
        ENGINE=docker
    else
        echo "ERROR: neither podman nor docker is installed" >&2
        exit 1
    fi
fi

IMAGE="${IMAGE:-dnscrypt-proxy:test}"
GENERATED_CONFIG="/tmp/dnscrypt-proxy.generated.toml"
LISTS_DIR="/etc/dnscrypt-proxy/lists"
MOUNT_SUFFIX="ro"
if [ "$ENGINE" = "podman" ]; then
    MOUNT_SUFFIX="ro,Z"
fi

run() {
    # Config-generation tests do not need dnscrypt-proxy to fetch remote
    # resolver lists, which is unreliable on CI runners without outbound DNS.
    "$ENGINE" run --rm -e SKIP_CONFIG_CHECK=true "$@"
}

run_validation() {
    "$ENGINE" run --rm "$@"
}

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

pass() {
    echo "ok: $*"
}

expect_contains() {
    # $1 = haystack, $2 = needle, $3 = test label
    if ! printf '%s' "$1" | grep -qF -- "$2"; then
        printf 'FAIL: %s\n  expected: %s\n  actual:\n%s\n' "$3" "$2" "$1" >&2
        exit 1
    fi
    pass "$3"
}

expect_not_contains() {
    if printf '%s' "$1" | grep -qF -- "$2"; then
        printf 'FAIL: %s\n  unexpected: %s\n' "$3" "$2" >&2
        exit 1
    fi
    pass "$3"
}

expect_valid_toml() {
    # $1 = config text, $2 = test label
    if ! command -v python3 >/dev/null 2>&1; then
        return 0
    fi
    if ! python3 -c 'import tomllib' >/dev/null 2>&1; then
        return 0
    fi
    if ! printf '%s' "$1" | python3 -c 'import sys, tomllib; tomllib.loads(sys.stdin.read())' >/tmp/dnscrypt-test-toml.err 2>&1; then
        printf 'FAIL: %s\n%s\n' "$2" "$(cat /tmp/dnscrypt-test-toml.err)" >&2
        exit 1
    fi
    pass "$2"
}

expect_mode() {
    # $1 = expected mode, $2 = label, $3 = file path inside container, rest = docker run args
    _mode="$1"; _label="$2"; _file="$3"; shift 3
    _actual="$(run "$@" stat -c '%a' "$_file")"
    if [ "$_actual" != "$_mode" ]; then
        printf 'FAIL: %s\n  expected mode: %s\n  actual mode: %s\n' "$_label" "$_mode" "$_actual" >&2
        exit 1
    fi
    pass "$_label"
}

echo "=== Testing dnscrypt-proxy image '$IMAGE' with '$ENGINE' ==="
echo

if [ "${SKIP_BUILD:-false}" != "true" ]; then
    echo "Building image..."
    "$ENGINE" build -t "$IMAGE" .
    echo
fi

# Test 1: default configuration
echo "Test 1: default configuration"
config="$(run "$IMAGE" cat "$GENERATED_CONFIG")"
expect_valid_toml "$config" "default config is valid TOML"
expect_contains "$config" "listen_addresses = ['127.0.0.1:53']" "default listen_addresses"
expect_contains "$config" "server_names = []" "default server_names"
expect_contains "$config" "cache = true" "cache enabled by default"
expect_contains "$config" "require_nolog = true" "require_nolog default"
expect_contains "$config" "ignore_system_dns = true" "ignore_system_dns default"
expect_not_contains "$config" "[query_log]" "query_log disabled by default"
echo

# Test 2: comma-separated lists are converted to TOML arrays
echo "Test 2: comma-separated list values"
config="$(run -e SERVER_NAMES="cloudflare,google" \
    -e LISTEN_ADDRESSES="0.0.0.0:5353" \
    "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "server_names = ['cloudflare', 'google']" "server_names from comma-separated list"
expect_contains "$config" "listen_addresses = ['0.0.0.0:5353']" "listen_addresses without brackets"
echo

# Test 3: TOML-style lists still work
echo "Test 3: TOML-style list values"
config="$(run -e SERVER_NAMES="['cloudflare', 'quad9']" \
    -e LISTEN_ADDRESSES="['0.0.0.0:5353', '[::]:5353']" \
    "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "server_names = ['cloudflare', 'quad9']" "server_names from TOML list"
expect_contains "$config" "listen_addresses = ['0.0.0.0:5353', '[::]:5353']" "multiple listen addresses"

config="$(run -e LISTEN_ADDRESSES="[::]:5353" "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "listen_addresses = ['[::]:5353']" "single bracketed IPv6 listen address"
echo

# Test 4: cache settings
echo "Test 4: cache settings"
config="$(run -e CACHE_SIZE="8192" -e CACHE_MIN_TTL="3600" "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "cache_size = 8192" "cache_size"
expect_contains "$config" "cache_min_ttl = 3600" "cache_min_ttl"
echo

# Test 5: monitoring UI
echo "Test 5: monitoring UI"
config="$(run -e MONITORING_UI_ENABLED="true" \
    -e MONITORING_UI_LISTEN="0.0.0.0:8080" \
    -e MONITORING_UI_USERNAME="admin" \
    -e MONITORING_UI_PASSWORD="secret" \
    "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "[monitoring_ui]" "monitoring_ui section"
expect_contains "$config" "enabled = true" "monitoring_ui enabled"
expect_contains "$config" "listen_address = \"0.0.0.0:8080\"" "monitoring_ui listen address"
expect_contains "$config" "username = \"admin\"" "monitoring_ui username"
echo

# Test 6: query logging
echo "Test 6: query logging"
config="$(run -e QUERY_LOG_FILE="/var/log/dnscrypt-proxy/query.log" \
    -e QUERY_LOG_FORMAT="ltsv" \
    "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "[query_log]" "query_log section"
expect_contains "$config" "file = \"/var/log/dnscrypt-proxy/query.log\"" "query_log file"
expect_contains "$config" "format = \"ltsv\"" "query_log format"
echo

# Test 7: blocked names are written to a file
echo "Test 7: blocked names"
config="$(run -e BLOCKED_NAMES="*.ads.com,tracking.example.com" "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "[blocked_names]" "blocked_names section"
expect_contains "$config" "blocked_names_file = \"$LISTS_DIR/blocked-names.txt\"" "blocked_names_file path"
blocked="$(run -e BLOCKED_NAMES="*.ads.com,tracking.example.com" "$IMAGE" cat "$LISTS_DIR/blocked-names.txt")"
expect_contains "$blocked" "*.ads.com" "blocked-names.txt content"
expect_contains "$blocked" "tracking.example.com" "blocked-names.txt content"
echo

# Test 8: optional top-level settings (proxy, log file)
echo "Test 8: optional top-level settings"
config="$(run \
    -e PROXY="socks5://127.0.0.1:9050" \
    -e LOG_FILE="/var/log/dnscrypt-proxy/dnscrypt-proxy.log" \
    "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "proxy = \"socks5://127.0.0.1:9050\"" "proxy"
expect_contains "$config" "log_file = \"/var/log/dnscrypt-proxy/dnscrypt-proxy.log\"" "log_file"
echo

# Test 9: custom mounted configuration is used as-is
echo "Test 9: custom mounted configuration"
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
cat > "$tmpdir/dnscrypt-proxy.toml" <<'EOF'
# custom configuration marker
server_names = ['cloudflare']
listen_addresses = ['127.0.0.1:53']
EOF
output="$(run -v "$tmpdir/dnscrypt-proxy.toml:/etc/dnscrypt-proxy/dnscrypt-proxy.toml:$MOUNT_SUFFIX" \
    "$IMAGE" cat /etc/dnscrypt-proxy/dnscrypt-proxy.toml)"
expect_contains "$output" "custom configuration marker" "mounted config is used"
expect_contains "$output" "server_names = ['cloudflare']" "mounted config content"

# warning should be visible when custom config is used
warn_output="$($ENGINE run --rm -v "$tmpdir/dnscrypt-proxy.toml:/etc/dnscrypt-proxy/dnscrypt-proxy.toml:$MOUNT_SUFFIX" "$IMAGE" sh -c 'true' 2>&1)"
expect_contains "$warn_output" "environment variables are ignored when a custom dnscrypt-proxy.toml is mounted" "custom config warning"
echo

# Test 10: invalid configuration fails the container
echo "Test 10: invalid configuration is rejected"
if run_validation -e MAX_CLIENTS="not-a-number" "$IMAGE" cat "$GENERATED_CONFIG" >/tmp/dnscrypt-test-invalid.out 2>/tmp/dnscrypt-test-invalid.err; then
    fail "invalid configuration was accepted"
fi
invalid_err="$(cat /tmp/dnscrypt-test-invalid.err)"
expect_contains "$invalid_err" "Configuration validation failed" "invalid config error message"
pass "invalid configuration is rejected"
echo

# Test 11: read-only root filesystem with generated lists
echo "Test 11: read-only root filesystem"
config="$(run --read-only --tmpfs /tmp -e BLOCKED_NAMES="*.ads.com" "$IMAGE" cat "$GENERATED_CONFIG")"
expect_contains "$config" "blocked_names_file = \"/tmp/dnscrypt-proxy/lists/blocked-names.txt\"" "read-only list path"
blocked="$(run --read-only --tmpfs /tmp -e BLOCKED_NAMES="*.ads.com" "$IMAGE" cat /tmp/dnscrypt-proxy/lists/blocked-names.txt)"
expect_contains "$blocked" "*.ads.com" "read-only list content"
echo

# Test 12: generated config file permissions
echo "Test 12: generated config permissions"
expect_mode "600" "runtime config is 0600" "/etc/dnscrypt-proxy/dnscrypt-proxy.toml" "$IMAGE"
expect_mode "600" "generated tmp config is 0600" "$GENERATED_CONFIG" "$IMAGE"
echo

# Test 13: custom config marker/hash behavior (modified file stays custom)
echo "Test 13: marker/hash preserves user-edited config in writable dir"
tmpdir2="$(mktemp -d)"
chmod 777 "$tmpdir2"
mount_opts="rw"
if [ "$ENGINE" = "podman" ]; then mount_opts="rw,Z"; fi
# generate once into writable mounted dir
run -v "$tmpdir2:/etc/dnscrypt-proxy:$mount_opts" -e SERVER_NAMES="cloudflare" "$IMAGE" sh -c 'true' >/dev/null 2>&1
# user edits config (file is owned by container uid after generation)
$ENGINE run --rm -v "$tmpdir2:/etc/dnscrypt-proxy:$mount_opts" --entrypoint sh "$IMAGE" -c "printf '# user edited\nlisten_addresses = [\"127.0.0.1:53\"]\n' > /etc/dnscrypt-proxy/dnscrypt-proxy.toml"
output2="$(run -v "$tmpdir2:/etc/dnscrypt-proxy:$mount_opts" "$IMAGE" cat /etc/dnscrypt-proxy/dnscrypt-proxy.toml)"
expect_contains "$output2" "# user edited" "user-edited config preserved"
echo

# Test 14: unchanged generated config is regenerated from env
echo "Test 14: generated config regenerates from env when marker matches"
tmpdir3="$(mktemp -d)"
chmod 777 "$tmpdir3"
run -v "$tmpdir3:/etc/dnscrypt-proxy:$mount_opts" -e SERVER_NAMES="cloudflare" "$IMAGE" sh -c 'true' >/dev/null 2>&1
run -v "$tmpdir3:/etc/dnscrypt-proxy:$mount_opts" -e SERVER_NAMES="quad9" "$IMAGE" sh -c 'true' >/dev/null 2>&1
config14="$($ENGINE run --rm --entrypoint cat -v "$tmpdir3:/etc/dnscrypt-proxy:$mount_opts" "$IMAGE" /etc/dnscrypt-proxy/dnscrypt-proxy.toml)"
expect_contains "$config14" "server_names = ['quad9']" "generated config regenerated from env"
rm -rf "$tmpdir2" "$tmpdir3" 2>/dev/null || true
echo

# Test 15: special characters in quoted values
echo "Test 15: TOML quoting for special characters"
config="$(run -e LOG_FILE='/var/log/dnscrypt-proxy/dns"crypt.log' -e MONITORING_UI_PASSWORD='p@ss"word' "$IMAGE" cat "$GENERATED_CONFIG")"
expect_valid_toml "$config" "quoted values produce valid TOML"
expect_contains "$config" 'log_file = "/var/log/dnscrypt-proxy/dns\"crypt.log"' "quoted log_file"
expect_contains "$config" 'password = "p@ss\"word"' "quoted password"
echo

echo "=== All tests passed ==="
