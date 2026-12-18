# Build stage
FROM golang:1.26-alpine AS builder

RUN apk add --no-cache git

WORKDIR /build

# Clone dnscrypt-proxy source
RUN git clone --depth=1 --branch 2.1.18 https://github.com/DNSCrypt/dnscrypt-proxy src

WORKDIR /build/src/dnscrypt-proxy

# Build the binary
RUN go build -ldflags="-s -w" -mod vendor

# Runtime stage
FROM alpine:3.23

# Install runtime dependencies
RUN apk add --no-cache \
    ca-certificates \
    tzdata \
    gettext \
    && rm -rf /var/cache/apk/*

# Create non-root user
# RUN addgroup -g 1000 nobody && \
#     adduser -D -u 1000 -G nobody nobody

# Create directories
RUN mkdir -p /etc/dnscrypt-proxy && \
    mkdir -p /var/log/dnscrypt-proxy && \
    mkdir -p /var/cache/dnscrypt-proxy && \
    chown -R nobody:nobody /etc/dnscrypt-proxy && \
    chown -R nobody:nobody /var/log/dnscrypt-proxy && \
    chown -R nobody:nobody /var/cache/dnscrypt-proxy

# Copy binary from builder
COPY --from=builder /build/src/dnscrypt-proxy/dnscrypt-proxy /usr/local/bin/dnscrypt-proxy

# Copy template and entrypoint
COPY config/dnscrypt-proxy.toml.template /etc/dnscrypt-proxy/dnscrypt-proxy.toml.template
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

# Make entrypoint executable
RUN chmod +x /usr/local/bin/docker-entrypoint.sh

# Expose DNS ports
EXPOSE 53/udp 53/tcp

# Expose monitoring UI port (optional)
EXPOSE 8080/tcp

# Note: Container needs NET_BIND_SERVICE capability to bind to port 53
# Run with: docker run --cap-add=NET_BIND_SERVICE ...
# Or use non-privileged port: -e LISTEN_ADDRESSES="['0.0.0.0:5353']"
USER nobody

# Set working directory
WORKDIR /etc/dnscrypt-proxy

# Set entrypoint
ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]

# Default command
CMD ["dnscrypt-proxy"]
