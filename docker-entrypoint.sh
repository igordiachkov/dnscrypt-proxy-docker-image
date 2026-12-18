#!/bin/sh
set -eu
umask 077

CONFIG_DIR="/etc/dnscrypt-proxy"
CONFIG_FILE="$CONFIG_DIR/dnscrypt-proxy.toml"
CONFIG_MARKER="$CONFIG_DIR/.generated"
TEMPLATE_FILE="/usr/share/dnscrypt-proxy/dnscrypt-proxy.toml.template"
GENERATED_CONFIG="/tmp/dnscrypt-proxy.generated.toml"
OPTIONAL_TOP_LEVEL="/tmp/dnscrypt-proxy.optional.toml"
RUNTIME_CONFIG="$CONFIG_FILE"
CAN_WRITE_CONFIG_DIR=false
LISTS_DIR="/tmp/dnscrypt-proxy/lists"

# Print one item per line from a list given either as a TOML-ish array
# (['a', 'b']), a comma-separated list (a,b) or a single value.
list_items() {
    _v="$1"
    # Strip outer TOML array brackets only for actual arrays/lists.
    # A bare bracketed IPv6 address like [::]:53 must be preserved.
    if printf '%s' "$_v" | grep -Eq '^[[:space:]]*\[.*\][[:space:]]*$'; then
        if printf '%s' "$_v" | grep -Eq "[,'\"]|^[[:space:]]*\[\][[:space:]]*$"; then
            _v="$(printf '%s' "$_v" | sed -e 's/^[[:space:]]*\[//' -e 's/\][[:space:]]*$//')"
        fi
    fi
    printf '%s' "$_v" \
        | tr -d "\"'" \
        | tr ',' '\n' \
        | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
        | sed -e '/^$/d'
}

# Convert a list to a TOML array of quoted strings.
toml_array() {
    _items="$(list_items "$1")"
    if [ -z "$_items" ]; then
        printf '[]'
    else
        printf '%s\n' "$_items" \
            | sed -e "s/.*/'&'/" -e '1!s/^/, /' \
            | tr -d '\n' \
            | sed -e 's/^/[/' -e 's/$/]/'
    fi
}

# Escape a value as a TOML basic string.
toml_quote() {
    printf '%s' "$1" | awk '
    BEGIN { ORS=""; printf "\"" }
    {
        gsub(/\\/, "\\\\")
        gsub(/"/, "\\\"")
        gsub(/\t/, "\\t")
        gsub(/\r/, "\\r")
        if (NR > 1) printf "\\n"
        printf "%s", $0
    }
    END { printf "\"" }'
}

config_hash() {
    sha256sum "$1" | awk '{print $1}'
}

is_generated_config() {
    [ -f "$CONFIG_FILE" ] || return 1
    [ -f "$CONFIG_MARKER" ] || return 1
    _expected="$(cat "$CONFIG_MARKER" 2>/dev/null || true)"
    [ -n "$_expected" ] || return 1
    _actual="$(config_hash "$CONFIG_FILE" 2>/dev/null || true)"
    [ "$_expected" = "$_actual" ]
}

# Run dnscrypt-proxy with the generated config, or execute an arbitrary
# command (useful for tests and debugging: `podman run --rm IMAGE cat FILE`).
exec_target() {
    if [ "$#" -eq 0 ]; then
        exec dnscrypt-proxy -config "$RUNTIME_CONFIG"
    fi
    if [ "$1" = "dnscrypt-proxy" ]; then
        shift
        exec dnscrypt-proxy -config "$RUNTIME_CONFIG" "$@"
    fi
    exec "$@"
}

# Check if a custom config is mounted (present, but not generated/owned by us)
if [ -f "$CONFIG_FILE" ] && ! is_generated_config; then
    echo "Using mounted configuration file: $CONFIG_FILE" >&2
    echo "WARNING: environment variables are ignored when a custom dnscrypt-proxy.toml is mounted" >&2
    exec_target "$@"
fi

echo "Generating configuration from environment variables..." >&2

# Determine where generated files can be written
if touch "$CONFIG_DIR/.write-test" 2>/dev/null; then
    rm -f "$CONFIG_DIR/.write-test"
    CAN_WRITE_CONFIG_DIR=true
    LISTS_DIR="$CONFIG_DIR/lists"
else
    CAN_WRITE_CONFIG_DIR=false
    LISTS_DIR="/tmp/dnscrypt-proxy/lists"
    echo "Config directory $CONFIG_DIR is not writable; generated files will use /tmp" >&2
fi
mkdir -p "$LISTS_DIR"
chmod 700 "$LISTS_DIR" 2>/dev/null || true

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
export BLOCKED_NAMES="${BLOCKED_NAMES:-}"
export BLOCKED_IPS="${BLOCKED_IPS:-}"
export ALLOWED_NAMES="${ALLOWED_NAMES:-}"
export ALLOWED_IPS="${ALLOWED_IPS:-}"
export RESOLVER_LIST_URL="${RESOLVER_LIST_URL:-https://download.dnscrypt.info/resolvers-list/v3/public-resolvers.md}"
export REFRESH_DELAY="${REFRESH_DELAY:-73}"
export MONITORING_UI_ENABLED="${MONITORING_UI_ENABLED:-false}"
export MONITORING_UI_LISTEN="${MONITORING_UI_LISTEN:-127.0.0.1:8080}"
export MONITORING_UI_USERNAME="${MONITORING_UI_USERNAME:-}"
export MONITORING_UI_PASSWORD="${MONITORING_UI_PASSWORD:-}"
export MONITORING_UI_PROMETHEUS="${MONITORING_UI_PROMETHEUS:-true}"

# Lists can be passed as TOML arrays or comma-separated values; normalise them
LISTEN_ADDRESSES="$(toml_array "$LISTEN_ADDRESSES")"
SERVER_NAMES="$(toml_array "$SERVER_NAMES")"
BOOTSTRAP_RESOLVERS="$(toml_array "$BOOTSTRAP_RESOLVERS")"
export LISTEN_ADDRESSES SERVER_NAMES BOOTSTRAP_RESOLVERS

# Quote string values that are interpolated into the template
LB_STRATEGY="$(toml_quote "$LB_STRATEGY")"
RESOLVER_LIST_URL="$(toml_quote "$RESOLVER_LIST_URL")"
MONITORING_UI_LISTEN="$(toml_quote "$MONITORING_UI_LISTEN")"
MONITORING_UI_USERNAME="$(toml_quote "$MONITORING_UI_USERNAME")"
MONITORING_UI_PASSWORD="$(toml_quote "$MONITORING_UI_PASSWORD")"
export LB_STRATEGY RESOLVER_LIST_URL MONITORING_UI_LISTEN MONITORING_UI_USERNAME MONITORING_UI_PASSWORD

# Optional top-level settings are injected into the template at a marker line
: > "$OPTIONAL_TOP_LEVEL"
if [ -n "${LOG_FILE:-}" ]; then
    printf "log_file = %s\n" "$(toml_quote "$LOG_FILE")" >> "$OPTIONAL_TOP_LEVEL"
fi
if [ -n "${PROXY:-}" ]; then
    printf "proxy = %s\n" "$(toml_quote "$PROXY")" >> "$OPTIONAL_TOP_LEVEL"
fi

envsubst < "$TEMPLATE_FILE" > "$GENERATED_CONFIG.tmp"
sed -e "/^# @@OPTIONAL_TOP_LEVEL@@$/r $OPTIONAL_TOP_LEVEL" \
    "$GENERATED_CONFIG.tmp" > "$GENERATED_CONFIG"
rm -f "$GENERATED_CONFIG.tmp"

# Query logging
if [ -n "$QUERY_LOG_FILE" ]; then
    {
        printf '\n[query_log]\n'
        printf "file = %s\n" "$(toml_quote "$QUERY_LOG_FILE")"
        printf "format = %s\n" "$(toml_quote "$QUERY_LOG_FORMAT")"
    } >> "$GENERATED_CONFIG"
fi

if [ -n "$NX_LOG_FILE" ]; then
    {
        printf '\n[nx_log]\n'
        printf "file = %s\n" "$(toml_quote "$NX_LOG_FILE")"
        printf "format = %s\n" "$(toml_quote "$NX_LOG_FORMAT")"
    } >> "$GENERATED_CONFIG"
fi

# Pattern-based lists are files for dnscrypt-proxy, so write them out first
append_list_section() {
    _section="$1"
    _file="$2"
    _value="$3"
    _items="$(list_items "$_value")"
    if [ -z "$_items" ]; then
        return 0
    fi
    printf '%s\n' "$_items" > "$LISTS_DIR/$_file"
    chmod 600 "$LISTS_DIR/$_file" 2>/dev/null || true
    {
        printf '\n[%s]\n' "$_section"
        printf "%s_file = %s\n" "$_section" "$(toml_quote "$LISTS_DIR/$_file")"
    } >> "$GENERATED_CONFIG"
}

append_list_section blocked_names blocked-names.txt "$BLOCKED_NAMES"
append_list_section blocked_ips blocked-ips.txt "$BLOCKED_IPS"
append_list_section allowed_names allowed-names.txt "$ALLOWED_NAMES"
append_list_section allowed_ips allowed-ips.txt "$ALLOWED_IPS"

# Validate configuration if not skipping
if [ "${SKIP_CONFIG_CHECK:-false}" != "true" ]; then
    echo "Validating configuration..." >&2
    if ! dnscrypt-proxy -config "$GENERATED_CONFIG" -check; then
        echo "ERROR: Configuration validation failed!" >&2
        echo "Generated config:" >&2
        cat "$GENERATED_CONFIG" >&2
        exit 1
    fi
fi

# Copy generated config to expected location (or keep it in /tmp on read-only filesystems)
chmod 600 "$GENERATED_CONFIG" 2>/dev/null || true
if [ "$CAN_WRITE_CONFIG_DIR" = "true" ] && cp "$GENERATED_CONFIG" "$CONFIG_FILE" 2>/dev/null; then
    chmod 600 "$CONFIG_FILE" 2>/dev/null || true
    config_hash "$CONFIG_FILE" > "$CONFIG_MARKER.tmp" 2>/dev/null && mv "$CONFIG_MARKER.tmp" "$CONFIG_MARKER" 2>/dev/null || rm -f "$CONFIG_MARKER.tmp"
    chmod 600 "$CONFIG_MARKER" 2>/dev/null || true
    RUNTIME_CONFIG="$CONFIG_FILE"
else
    echo "Using generated config at $GENERATED_CONFIG" >&2
    RUNTIME_CONFIG="$GENERATED_CONFIG"
fi
chmod 600 "$RUNTIME_CONFIG" 2>/dev/null || true

echo "Starting dnscrypt-proxy..." >&2
exec_target "$@"
