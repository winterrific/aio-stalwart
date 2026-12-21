# Build mail server docker container
# From https://github.com/stalwartlabs/mail-server/blob/main/Dockerfile
FROM ghcr.io/stalwartlabs/stalwart:v1.3.2@sha256:387e8b7a1ff8b51356c67b7f9df2e4832d6f9015ed17237324a5d0207619028a

# Switch user to root; needed for AIO to work due to additional package and reading certificates from caddy
USER root

# Install curl for heathcheck
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl=8.14.1-2+deb13u7 bind9-dnsutils=1:9.20.30-1~deb13u1 xz-utils=5.8.1-1+deb13u2\
    && rm -rf /var/lib/apt/lists/*

# Copy local binaries and stalwart-cli
COPY --chmod=775 bin/* /usr/local/bin/

# Download the matching prebuilt stalwart-cli binary
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ARG TARGETARCH
ARG STALWART_CLI_VERSION=v2.0.2
ARG STALWART_CLI_SHA256_AARCH64=66b9129d36288396934a5296b49c595280e91dd1d323100f205e26bc21fbf51c
ARG STALWART_CLI_SHA256_AMD64=71027ee7205085bb88994668fba018866de0620a4185ae758ef25ef405d694d5
RUN case "${TARGETARCH}" in \
        arm64) CLI_TUPLE=aarch64-unknown-linux-musl; CLI_SHA=${STALWART_CLI_SHA256_AARCH64} ;; \
        amd64) CLI_TUPLE=x86_64-unknown-linux-musl;  CLI_SHA=${STALWART_CLI_SHA256_AMD64} ;; \
        *) echo "unsupported arch ${TARGETARCH}"; exit 1 ;; \
    esac && \
    curl -fsSL -o /tmp/stalwart-cli.tar.xz \
      "https://github.com/stalwartlabs/cli/releases/download/${STALWART_CLI_VERSION}/stalwart-cli-${CLI_TUPLE}.tar.xz" && \
    echo "${CLI_SHA}  /tmp/stalwart-cli.tar.xz" | sha256sum -c - && \
    tar -xJf /tmp/stalwart-cli.tar.xz -C /tmp && \
    install -m 775 /tmp/stalwart-cli-*/stalwart-cli /usr/local/bin/ && \
    rm -rf /tmp/stalwart-cli*

EXPOSE 10003

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
  CMD ["bash", "/usr/local/bin/healthcheck"]

ENTRYPOINT [ "/usr/local/bin/entrypoint" ]
CMD ["/usr/local/bin/stalwart", "--config", "/opt/stalwart-mail/etc/config.json"]

# Needed for Nextcloud AIO so that image cleanup can work. 
# Unfortunately, this needs to be set in the Dockerfile in order to work.
LABEL org.label-schema.vendor="Nextcloud"
LABEL org.opencontainers.image.source=https://github.com/winterrific/aio-stalwart
LABEL org.opencontainers.image.description="Stalwart community container for Nextcloud-AIO."
LABEL org.opencontainers.image.licenses=AGPL-3.0-only
