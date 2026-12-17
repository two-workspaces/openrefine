FROM caddy:2.11.9 AS caddy

FROM eclipse-temurin:21.0.13.1_2-jre-noble

# upgrade: github OpenRefine/OpenRefine
ARG OPENREFINE_VERSION=3.10.1
ARG OPENREFINE_SHA256=806e38e415fa98c2dee400de575992514557a4e37e82c670b7cd2e34d667c4ba

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates curl procps; \
    rm -rf /var/lib/apt/lists/*; \
    curl -fsSL -o /tmp/openrefine.tar.gz \
      "https://github.com/OpenRefine/OpenRefine/releases/download/${OPENREFINE_VERSION}/openrefine-linux-${OPENREFINE_VERSION}.tar.gz"; \
    echo "${OPENREFINE_SHA256}  /tmp/openrefine.tar.gz" | sha256sum -c -; \
    mkdir -p /opt/openrefine; \
    tar -xzf /tmp/openrefine.tar.gz -C /opt/openrefine --strip-components=1; \
    rm /tmp/openrefine.tar.gz; \
    mkdir -p /data

COPY --from=caddy /usr/bin/caddy /usr/bin/caddy
COPY railway.ini Caddyfile Caddyfile.notice notice.html /opt/railway/
COPY railway-entrypoint.sh /usr/local/bin/railway-entrypoint.sh

ENV PORT=8080
WORKDIR /opt/openrefine
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/railway-entrypoint.sh"]
