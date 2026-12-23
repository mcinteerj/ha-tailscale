# Tailscale's own binaries, checked against the hashes below, and a small script. Nothing else.
FROM alpine:3.23
ARG TARGETARCH
ARG BUILD_ARCH
ENV TS_VERSION=@V@
RUN set -eu; \
  apk add --no-cache ca-certificates jq; \
  case "${TARGETARCH:-$BUILD_ARCH}" in \
    amd64) A=amd64; H=@AMD@ ;; \
    arm64|aarch64) A=arm64; H=@ARM@ ;; \
    *) echo "no Tailscale for this machine"; exit 1 ;; \
  esac; \
  wget -q -O /tmp/ts.tgz "https://pkgs.tailscale.com/stable/tailscale_${TS_VERSION}_${A}.tgz"; \
  echo "$H  /tmp/ts.tgz" | sha256sum -c -; \
  tar -xzf /tmp/ts.tgz -C /tmp; \
  mv "/tmp/tailscale_${TS_VERSION}_${A}/tailscale" "/tmp/tailscale_${TS_VERSION}_${A}/tailscaled" /usr/local/bin/; \
  rm -rf /tmp/*
COPY run.sh /run.sh
CMD ["/bin/sh", "/run.sh"]
