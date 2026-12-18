#!/bin/bash
# Test script for dnscrypt-proxy Docker image configuration generation

set -e

echo "=== Testing dnscrypt-proxy configuration generation ==="
echo

# Test 1: Default configuration
echo "Test 1: Default configuration"
echo "-------------------------------"
docker run --rm \
  -e SKIP_CONFIG_CHECK=true \
  dnscrypt-proxy:test \
  cat /tmp/dnscrypt-proxy.generated.toml | head -20
echo

# Test 2: Custom server names
echo "Test 2: Custom server names (cloudflare, google)"
echo "------------------------------------------------"
docker run --rm \
  -e SERVER_NAMES="['cloudflare', 'google']" \
  -e SKIP_CONFIG_CHECK=true \
  dnscrypt-proxy:test \
  grep -A 1 "server_names" /tmp/dnscrypt-proxy.generated.toml
echo

# Test 3: Cache configuration
echo "Test 3: Cache configuration"
echo "---------------------------"
docker run --rm \
  -e CACHE_SIZE="8192" \
  -e CACHE_MIN_TTL="3600" \
  -e SKIP_CONFIG_CHECK=true \
  dnscrypt-proxy:test \
  grep -E "cache_size|cache_min_ttl|cache_max_ttl" /tmp/dnscrypt-proxy.generated.toml
echo

# Test 4: Monitoring UI enabled
echo "Test 4: Monitoring UI enabled"
echo "-----------------------------"
docker run --rm \
  -e MONITORING_UI_ENABLED="true" \
  -e MONITORING_UI_LISTEN="0.0.0.0:8080" \
  -e SKIP_CONFIG_CHECK=true \
  dnscrypt-proxy:test \
  grep -A 5 "\[monitoring_ui\]" /tmp/dnscrypt-proxy.generated.toml
echo

# Test 5: Blocked names
echo "Test 5: Blocked names"
echo "--------------------"
docker run --rm \
  -e BLOCKED_NAMES="['*.ads.com', 'tracking.example.com']" \
  -e SKIP_CONFIG_CHECK=true \
  dnscrypt-proxy:test \
  grep -A 2 "\[blocked_names\]" /tmp/dnscrypt-proxy.generated.toml
echo

echo "=== All tests completed ==="
