# Build stalwart-cli first to bundle it with the server
FROM rust:1.100.0@sha256:e84068000361bf3d4a5ba2b7647f62893528b1eb9f847d7a23b493f5ce8ea254 AS builder
WORKDIR /app
RUN git clone https://github.com/stalwartlabs/cli.git
WORKDIR /app/cli
RUN git checkout v2.0.1 && \
    cargo build --release --locked

# Build mail server docker container
# From https://github.com/stalwartlabs/mail-server/blob/main/Dockerfile
FROM ghcr.io/stalwartlabs/stalwart:v1.2.4@sha256:df7bab393cf4cf35c66358cec777d8329049b523ec0a3846f79741f9136b4518

# Copy local binaries and stalwart-cli
COPY --chmod=775 bin/* /usr/local/bin/
COPY --chmod=775 --from=builder /app/cli/target/release/stalwart-cli /usr/local/bin/

# Switch user to root; needed for AIO to work due to additional package and reading certificates from caddy
USER root

# Install curl for heathcheck
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl=8.14.1-2+deb13u7 bind9-dnsutils=1:9.20.30-1~deb13u1 xz-utils=5.8.1-1+deb13u2\
    && rm -rf /var/lib/apt/lists/*

RUN set -o pipefail && \
    curl --proto '=https' --tlsv1.2 -LsSf https://github.com/stalwartlabs/stalwart-migrate/releases/download/v1.1.0/stalwart-migrate-installer.sh \
    -o ./stalwart-migrate-installer.sh \
    && printf '%s\n' 'af00c46f7838ef6ad1314bda1331129d6c8fc1d8ae12de11bfd71ad27a66e7af  ./stalwart-migrate-installer.sh' | sha256sum --check - \
    && sh ./stalwart-migrate-installer.sh --version 1.1.0 \
    && rm ./stalwart-migrate-installer.sh

EXPOSE 10003

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
  CMD ["bash", "/usr/local/bin/healthcheck"]

ENTRYPOINT [ "/usr/local/bin/entrypoint" ]
CMD ["/usr/local/bin/stalwart", "--config", "/opt/stalwart-mail/etc/config.json"]

# Needed for Nextcloud AIO so that image cleanup can work. 
# Unfortunately, this needs to be set in the Dockerfile in order to work.
LABEL org.label-schema.vendor="Nextcloud"
