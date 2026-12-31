FROM docker.io/linuxserver/mariadb:latest AS builder

ARG VERSION
ARG TRACKING_GIT_REPO=AthenZ/athenz
ARG TRACKING_GIT_REF=
# date -u +'%Y-%m-%dT%H:%M:%SZ'
ARG BUILD_DATE
# git rev-parse --short HEAD
ARG VCS_REF

ENV VERSION=$VERSION
ENV BUILD_DATE=$BUILD_DATE
ENV VCS_REF=$VCS_REF

LABEL org.opencontainers.image.version=$VERSION
LABEL org.opencontainers.image.revision=$VCS_REF
LABEL org.opencontainers.image.created=$BUILD_DATE
LABEL org.opencontainers.image.title="Athenz DB"
LABEL org.opencontainers.image.authors="ctyano <ctyano@duck.com>"
LABEL org.opencontainers.image.vendor="ctyano <ctyano@duck.com>"
LABEL org.opencontainers.image.url="ghcr.io/ctyano/athenz-db"
LABEL org.opencontainers.image.documentation="https://www.athenz.io/"
LABEL org.opencontainers.image.source="https://github.com/AthenZ/athenz"

WORKDIR /config/initdb.d

COPY LICENSE /usr/share/licenses/athenz-distribution/GPL-3.0-only.txt
COPY licenses/README.md licenses/GPL-2.0-only.txt /usr/share/licenses/athenz-distribution/
COPY licenses/Apache-2.0.txt /usr/share/licenses/athenz/

COPY ./docker/db/schema/zms_user.sql /config/initdb.d/zms_user.sql
COPY ./docker/db/schema/zts_user.sql /config/initdb.d/zts_user.sql
RUN set -eux; \
    schema_ref="${TRACKING_GIT_REF:-v${VERSION}}"; \
    for service in zms zts; do \
        curl -fSL --retry 3 --connect-timeout 10 --max-time 30 --retry-max-time 90 \
            "https://raw.githubusercontent.com/${TRACKING_GIT_REPO}/${schema_ref}/servers/${service}/schema/${service}_server.sql" \
            -o "/config/initdb.d/${service}_server.sql"; \
    done

VOLUME /config/databases

ENV TZ='Asia/Tokyo'
ENV PUID='1000'
ENV PGID='1000'
ENV MYSQL_ROOT_PASSWORD=''

HEALTHCHECK --interval=5s --timeout=3s --start-period=10s --retries=3 \
  CMD nc -vz 127.0.0.1 3306 \
  || exit 1
