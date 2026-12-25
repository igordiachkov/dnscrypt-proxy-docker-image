# syntax=docker/dockerfile:1

ARG DNSCRYPT_VERSION=2.1.18

# Build stage
FROM --platform=$BUILDPLATFORM golang:1.26-alpine AS builder

ARG DNSCRYPT_VERSION
ARG TARGETOS=linux
ARG TARGETARCH=amd64

RUN apk add --no-cache git

WORKDIR /build

# Clone dnscrypt-proxy source at the pinned version
RUN git clone --depth=1 --branch "${DNSCRYPT_VERSION}" \
    https://github.com/DNSCrypt/dnscrypt-proxy src

WORKDIR /build/src/dnscrypt-proxy

# Cross-compile for the target platform (this stage runs natively on the build host)
RUN CGO_ENABLED=0 GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" \
    go build -ldflags="-s -w" -mod vendor

# Runtime stage
FROM alpine:3.25

ARG DNSCRYPT_VERSION

LABEL org.opencontainers.image.title="dnscrypt-proxy" \
      org.opencontainers.image.description="DNSCrypt and DNS-over-HTTPS proxy configured through environment variables" \
      org.opencontainers.image.source="https://github.com/igordiachkov/dnscrypt-proxy-docker-image" \
      org.opencontainers.image.url="https://github.com/igordiachkov/dnscrypt-proxy-docker-image" \
      org.opencontainers.image.licenses="ISC" \
      org.opencontainers.image.version="${DNSCRYPT_VERSION}"

# Install runtime dependencies
RUN apk add --no-cache \
        ca-certificates \
        tzdata \
        gettext \
    && rm -rf /var/cache/apk/*

# Create unprivileged user and writable directories
RUN addgroup -g 1000 dnscrypt \
    && adduser -D -H -u 1000 -G dnscrypt -s /sbin/nologin dnscrypt \
    && mkdir -p /etc/dnscrypt-proxy /var/log/dnscrypt-proxy /var/cache/dnscrypt-proxy /usr/share/dnscrypt-proxy

# Copy binary from builder
COPY --from=builder /build/src/dnscrypt-proxy/dnscrypt-proxy /usr/local/bin/dnscrypt-proxy

# Copy template and entrypoint (template lives outside /etc so a mounted
# /etc/dnscrypt-proxy/dnscrypt-proxy.toml is not shadowed by it)
COPY config/dnscrypt-proxy.toml.template /usr/share/dnscrypt-proxy/dnscrypt-proxy.toml.template
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

RUN chmod +x /usr/local/bin/docker-entrypoint.sh \
    && chown -R dnscrypt:dnscrypt /etc/dnscrypt-proxy /var/log/dnscrypt-proxy /var/cache/dnscrypt-proxy

# Expose DNS ports
EXPOSE 53/udp 53/tcp

# Expose monitoring UI port (optional)
EXPOSE 8080/tcp

# Note: rootless Podman cannot bind port 53 by default. Either run with
# --sysctl net.ipv4.ip_unprivileged_port_start=0 or use a non-privileged port:
# -e LISTEN_ADDRESSES="0.0.0.0:5353"
USER dnscrypt

# Set working directory
WORKDIR /etc/dnscrypt-proxy

# Set entrypoint
ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]

# Default command
CMD ["dnscrypt-proxy"]
