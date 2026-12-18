#!/bin/sh
set -e

CONFIG_FILE="/etc/dnscrypt-proxy/dnscrypt-proxy.toml"
TEMPLATE_FILE="/etc/dnscrypt-proxy/dnscrypt-proxy.toml.template"
GENERATED_CONFIG="/tmp/dnscrypt-proxy.generated.toml"

# Check if custom config is mounted
if [ -f "$CONFIG_FILE" ] && [ ! -f "$TEMPLATE_FILE" ]; then
    # User mounted their own config file, use it directly
    echo "Using mounted configuration file: $CONFIG_FILE"
    exec dnscrypt-proxy -config "$CONFIG_FILE" "$@"
fi

# Generate configuration from template using envsubst
echo "Generating configuration from environment variables..."

# Export all variables for envsubst
export LISTEN_ADDRESSES="${LISTEN_ADDRESSES:-127.0.0.1:53}"
export MAX_CLIENTS="${MAX_CLIENTS:-250}"
export SERVER_NAMES="${SERVER_NAMES:-[]}"
export IPV4_SERVERS="${IPV4_SERVERS:-true}"
export IPV6_SERVERS="${IPV6_SERVERS:-false}"
export DNSCRYPT_SERVERS="${DNSCRYPT_SERVERS:-true}"
export DOH_SERVERS="${DOH_SERVERS:-true}"
export ODOH_SERVERS="${ODOH_SERVERS:-false}"
export REQUIRE_DNSSEC="${REQUIRE_DNSSEC:-false}"
export REQUIRE_NOLOG="${REQUIRE_NOLOG:-true}"
export REQUIRE_NOFILTER="${REQUIRE_NOFILTER:-true}"
export FORCE_TCP="${FORCE_TCP:-false}"
export HTTP3="${HTTP3:-false}"
export HTTP3_PROBE="${HTTP3_PROBE:-false}"
export TIMEOUT="${TIMEOUT:-5000}"
export KEEPALIVE="${KEEPALIVE:-30}"
export BOOTSTRAP_RESOLVERS="${BOOTSTRAP_RESOLVERS:-['9.9.9.11:53', '8.8.8.8:53']}"
export IGNORE_SYSTEM_DNS="${IGNORE_SYSTEM_DNS:-true}"
export LB_STRATEGY="${LB_STRATEGY:-wp2}"
export LB_ESTIMATOR="${LB_ESTIMATOR:-true}"
export CACHE="${CACHE:-true}"
export CACHE_SIZE="${CACHE_SIZE:-4096}"
export CACHE_MIN_TTL="${CACHE_MIN_TTL:-2400}"
export CACHE_MAX_TTL="${CACHE_MAX_TTL:-86400}"
export CACHE_NEG_MIN_TTL="${CACHE_NEG_MIN_TTL:-60}"
export CACHE_NEG_MAX_TTL="${CACHE_NEG_MAX_TTL:-600}"
export LOG_LEVEL="${LOG_LEVEL:-2}"
export LOG_FILE="${LOG_FILE:-}"
export USE_SYSLOG="${USE_SYSLOG:-false}"
export LOG_FILES_MAX_SIZE="${LOG_FILES_MAX_SIZE:-10}"
export LOG_FILES_MAX_AGE="${LOG_FILES_MAX_AGE:-7}"
export LOG_FILES_MAX_BACKUPS="${LOG_FILES_MAX_BACKUPS:-1}"
export QUERY_LOG_FILE="${QUERY_LOG_FILE:-}"
export QUERY_LOG_FORMAT="${QUERY_LOG_FORMAT:-tsv}"
export NX_LOG_FILE="${NX_LOG_FILE:-}"
export NX_LOG_FORMAT="${NX_LOG_FORMAT:-tsv}"
export BLOCKED_NAMES="${BLOCKED_NAMES:-[]}"
export BLOCKED_IPS="${BLOCKED_IPS:-[]}"
export ALLOWED_NAMES="${ALLOWED_NAMES:-[]}"
export ALLOWED_IPS="${ALLOWED_IPS:-[]}"
export RESOLVER_LIST_URL="${RESOLVER_LIST_URL:-https://download.dnscrypt.info/resolvers-list/v3/public-resolvers.md}"
export REFRESH_DELAY="${REFRESH_DELAY:-73}"
export MONITORING_UI_ENABLED="${MONITORING_UI_ENABLED:-false}"
export MONITORING_UI_LISTEN="${MONITORING_UI_LISTEN:-127.0.0.1:8080}"
export MONITORING_UI_USERNAME="${MONITORING_UI_USERNAME:-""}"
export MONITORING_UI_PASSWORD="${MONITORING_UI_PASSWORD:-""}"
export MONITORING_UI_PROMETHEUS="${MONITORING_UI_PROMETHEUS:-true}"

# Generate config from template
envsubst < "$TEMPLATE_FILE" > "$GENERATED_CONFIG"

# Validate configuration if not skipping
if [ "${SKIP_CONFIG_CHECK:-false}" != "true" ]; then
    echo "Validating configuration..."
    if ! dnscrypt-proxy -config "$GENERATED_CONFIG" -check 2>&1; then
        echo "ERROR: Configuration validation failed!"
        echo "Generated config:"
        cat "$GENERATED_CONFIG"
        exit 1
    fi
fi

# Copy generated config to expected location
cp "$GENERATED_CONFIG" "$CONFIG_FILE"

echo "Starting dnscrypt-proxy..."
exec dnscrypt-proxy -config "$CONFIG_FILE" "$@"
