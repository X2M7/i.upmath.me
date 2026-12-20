# syntax=docker/dockerfile:1
ARG DEBIAN_IMAGE=debian:13-slim@sha256:f6b08b09a05725f9431502d3b5714f5c4576e82c1a84fa1debe0c24a7e0c3ec4
FROM ${DEBIAN_IMAGE} AS texlive
ARG TARGETARCH
COPY docker/texlive.profile docker/install-texlive.sh /tmp/
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl wget gnupg ghostscript perl xz-utils \
    && /bin/sh /tmp/install-texlive.sh "$TARGETARCH" /tmp/texlive.profile

# The HTTP renderer does not use the standalone Java tooling. Remove it in a
# separate layer so rebuilding a runtime image can reuse the signed TeX install.
RUN /opt/texlive/bin/tlmgr remove --force tlcockpit latex2nemeth texplate \
    && test ! -e /usr/local/texlive/2025/texmf-dist/scripts/tlcockpit/tlcockpit.jar \
    && test ! -e /usr/local/texlive/2025/texmf-dist/scripts/latex2nemeth/latex2nemeth.jar \
    && test ! -e /usr/local/texlive/2025/texmf-dist/scripts/texplate/texplate.jar

# Build the maintained converter against the same Debian release on each architecture.
# Pinned release asset digest from the upstream release API.
FROM ${DEBIAN_IMAGE} AS dvisvgm-build
RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential ca-certificates curl pkg-config libfreetype-dev libgs-dev libkpathsea-dev libbrotli-dev libwoff-dev libpotrace-dev libxxhash-dev zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /tmp/dvisvgm
RUN curl --fail --silent --show-error --location --retry 3 --proto '=https' --proto-redir '=https' \
        https://github.com/mgieseki/dvisvgm/releases/download/3.7/dvisvgm-3.7.tar.gz -o source.tar.gz \
    && printf '%s  %s\n' 'e80a8e97681091717a97c6de7fd9dfa564f282f47484c2d289b0b26dd5d60f24' source.tar.gz | sha256sum -c - \
    && tar -xzf source.tar.gz --strip-components=1 \
    && ./configure --disable-manpage CXXFLAGS='-O2 -g0' \
    && make -j4 \
    && install -D -m 0755 -s src/dvisvgm /out/dvisvgm \
    && /out/dvisvgm --version \
    && ldd /out/dvisvgm
RUN install -D -m 0644 COPYING /out/dvisvgm.COPYING

FROM ${DEBIAN_IMAGE} AS node-build
ARG TARGETARCH
COPY docker/install-node.sh /tmp/install-node.sh
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl xz-utils \
    && sh /tmp/install-node.sh "$TARGETARCH"

# Rebuild the signed Debian source with the reviewed downstream patch series.
FROM ${DEBIAN_IMAGE} AS libxml_patch
ENV DEB_BUILD_PROFILES=nopython DEB_BUILD_OPTIONS="nocheck parallel=4"
COPY docker/libxml2/ /inputs/
RUN /bin/sh /inputs/fetch-debian.sh
RUN --network=none /bin/bash /inputs/build-package.sh \
    && cd /out && sha256sum libxml2-patched.deb > libxml2-patched.sha256

# Reviewable source backport: pin Debian source, rebuild against trixie
# tooling, and apply the additional upstream Expat fix before compilation.
FROM ${DEBIAN_IMAGE} AS expat_patch
COPY docker/expat/ /inputs/
RUN /bin/sh /inputs/fetch-debian.sh
RUN --network=none /bin/sh /inputs/build-package.sh

# Rebuild the fixed Xorg libraries with stable binary build dependencies.
FROM ${DEBIAN_IMAGE} AS xorg_security
COPY docker/xorg-security/ /inputs/
RUN /bin/sh /inputs/fetch-debian.sh
RUN --network=none /bin/sh /inputs/build-package.sh

FROM ${DEBIAN_IMAGE} AS tiff_security
COPY docker/tiff/ /inputs/
RUN /bin/sh /inputs/fetch-debian.sh
RUN --network=none /bin/sh /inputs/build-package.sh

FROM ${DEBIAN_IMAGE} AS ncurses_security
COPY docker/ncurses/ /inputs/
RUN /bin/sh /inputs/fetch-debian.sh
RUN --network=none /bin/sh /inputs/build-package.sh

FROM ${DEBIAN_IMAGE} AS stable_security_source
COPY docker/debian-security/ /inputs/

FROM stable_security_source AS acl_security
RUN /bin/sh /inputs/fetch.sh acl
RUN --network=none /bin/sh /inputs/build.sh acl

FROM stable_security_source AS x11_security
RUN /bin/sh /inputs/fetch.sh x11
RUN --network=none /bin/sh /inputs/build.sh x11

FROM ${DEBIAN_IMAGE} AS sqlite_security
COPY docker/sqlite-security/ /inputs/
RUN /bin/sh /inputs/fetch-debian.sh
RUN --network=none /bin/sh /inputs/build-package.sh

FROM stable_security_source AS util_linux_security
RUN /bin/sh /inputs/fetch.sh util-linux
RUN --network=none /bin/sh /inputs/build.sh util-linux

FROM ${DEBIAN_IMAGE}

ARG PHP_MIN_VERSION=8.4.29-1~deb13u1

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

EXPOSE 80
STOPSIGNAL SIGQUIT
HEALTHCHECK --interval=30s --timeout=3s --start-period=30s --retries=3 \
    CMD ["php", "-r", "$s=@fsockopen('127.0.0.1',80,$errno,$errstr,2); if (!$s) { exit(1); } fwrite($s, \"GET /latex.js HTTP/1.0\\r\\nHost: localhost\\r\\n\\r\\n\"); $status=fgets($s); fclose($s); exit(is_string($status) && str_contains($status, ' 200 ') ? 0 : 1);"]

WORKDIR /var/www/i.upmath.me

COPY --from=texlive /usr/local/texlive /usr/local/texlive
COPY --from=texlive /opt/texlive /opt/texlive

ARG DEBIAN_FRONTEND=noninteractive

# Install current Debian security updates; exact pinning would prevent future fixes.
# Keep the audited SQLite/lastlog2 libraries from the base runtime through APT cleanup.
# PHP-FPM accepts a tmpfiles provider; the container does not boot systemd.
# hadolint ignore=DL3008
RUN --mount=type=bind,from=libxml_patch,source=/out,target=/tmp/libxml_patch,readonly --mount=type=bind,from=expat_patch,source=/out,target=/tmp/expat_patch,readonly --mount=type=bind,from=xorg_security,source=/out,target=/tmp/xorg_security,readonly --mount=type=bind,from=tiff_security,source=/out,target=/tmp/tiff_security,readonly --mount=type=bind,from=ncurses_security,source=/out,target=/tmp/ncurses_security,readonly --mount=type=bind,from=acl_security,source=/out,target=/tmp/acl_security,readonly --mount=type=bind,from=x11_security,source=/out,target=/tmp/x11_security,readonly --mount=type=bind,from=sqlite_security,source=/out,target=/tmp/sqlite_security,readonly --mount=type=bind,from=util_linux_security,source=/out,target=/tmp/util_linux_security,readonly \
    (cd /tmp/libxml_patch && sha256sum -c libxml2-patched.sha256) \
    && (cd /tmp/expat_patch && sha256sum -c libexpat1-patched.sha256) \
    && (cd /tmp/xorg_security && sha256sum -c xorg-packages.sha256) \
    && (cd /tmp/tiff_security && sha256sum -c libtiff6-patched.sha256) \
    && (cd /tmp/ncurses_security && sha256sum -c ncurses.sha256) \
    && (cd /tmp/acl_security && sha256sum -c packages.sha256) \
    && (cd /tmp/x11_security && sha256sum -c packages.sha256) \
    && (cd /tmp/sqlite_security && sha256sum -c sqlite-package.sha256) \
    && (cd /tmp/util_linux_security && sha256sum -c packages.sha256) \
    && apt-get -o APT::Update::Error-Mode=any update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends \
    ca-certificates \
    fonts-noto-cjk \
    nginx libnginx-mod-http-lua libnginx-mod-http-ndk \
    zip unzip \
    systemd-standalone-tmpfiles php8.4-fpm mount- \
    /tmp/xorg_security/libfontenc1-rebuilt.deb /tmp/xorg_security/libxrender1-rebuilt.deb \
    /tmp/tiff_security/libtiff6-patched.deb \
    /tmp/ncurses_security/libncursesw6.deb /tmp/ncurses_security/libtinfo6.deb \
    /tmp/ncurses_security/ncurses-base.deb /tmp/ncurses_security/ncurses-bin.deb \
    /tmp/acl_security/libacl1.deb /tmp/x11_security/libx11-6.deb /tmp/x11_security/libx11-data.deb \
    /tmp/sqlite_security/libsqlite3-0-rebuilt.deb \
    /tmp/util_linux_security/bsdutils.deb /tmp/util_linux_security/libblkid1.deb /tmp/util_linux_security/liblastlog2-2.deb \
    /tmp/util_linux_security/libmount1.deb /tmp/util_linux_security/libsmartcols1.deb /tmp/util_linux_security/libuuid1.deb \
    /tmp/util_linux_security/login.deb /tmp/util_linux_security/util-linux.deb \
    /tmp/expat_patch/libexpat1-patched.deb \
    /tmp/libxml_patch/libxml2-patched.deb \
    php8.4-curl \
    php8.4-xml \
    php8.4-gd \
    composer \
    ghostscript \
    librsvg2-bin \
    libkpathsea6 libpotrace0 libwoff1 libxxhash0 libbrotli1 libfreetype6 libstdc++6 \
    tini \
    && dpkg-query -W libxml2 | grep -F "2.12.7+dfsg+really2.9.14-2.1+deb13u3+upmath2" \
    && test "$(dpkg-query -W -f='${Version}' libexpat1)" = 2.11.0-2+upmath1 \
    && test "$(dpkg-query -W -f='${Version}' libfontenc1)" = 1:1.1.10-1 \
    && test "$(dpkg-query -W -f='${Version}' libxrender1)" = 1:0.9.13-1 \
    && test "$(dpkg-query -W -f='${Version}' libtiff6)" = 4.7.2-1+upmath1 \
    && apt-mark manual libsqlite3-0 liblastlog2-2 \
    && dpkg --audit \
    && php_version="$(dpkg-query -W -f='${Version}' php8.4-fpm)" \
    && if ! dpkg --compare-versions "$php_version" ge "$PHP_MIN_VERSION"; then echo "PHP package $php_version is older than required $PHP_MIN_VERSION" >&2; exit 1; fi \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/

# The wrapper points Debian kpathsea at the bundled TeX Live fonts/config.
RUN --mount=type=bind,from=dvisvgm-build,source=/out/dvisvgm,target=/tmp/dvisvgm-new \
    install -m 0755 /tmp/dvisvgm-new /opt/texlive/bin/dvisvgm-upmath
COPY docker/dvisvgm-wrapper.sh /tmp/dvisvgm-wrapper.sh
RUN install -m 0755 /tmp/dvisvgm-wrapper.sh /opt/texlive/bin/dvisvgm \
    && rm /tmp/dvisvgm-wrapper.sh \
    && test "$(/opt/texlive/bin/dvisvgm --version)" = "dvisvgm 3.7"

COPY --from=dvisvgm-build /out/dvisvgm.COPYING /usr/local/share/doc/dvisvgm/COPYING
COPY --from=node-build /opt/node/bin/node /usr/bin/node
COPY --from=node-build /opt/node/LICENSE /usr/local/share/doc/nodejs/LICENSE
COPY . .

RUN composer install --no-dev --no-interaction --no-progress --prefer-dist --optimize-autoloader \
    && composer audit --locked --no-dev \
    && apt-get purge -y composer zip unzip php8.4-curl libcurl4t64 \
    && apt-get autoremove -y \
    && test "$(dpkg-query -W -f='${Version}' libsqlite3-0)" = 3.55.0-1+upmath1 \
    && test "$(dpkg-query -W -f='${Version}' liblastlog2-2)" = 2.42.4-1+upmath1 \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/

RUN --mount=type=bind,from=node-build,source=/opt/node,target=/opt/node-build \
    PATH=/opt/node-build/bin:$PATH npm install --prefix /tmp/yarn --global yarn@1.22.22 \
    && export PATH=/tmp/yarn/bin:$PATH \
    && yarn install --frozen-lockfile --non-interactive \
    && yarn build \
    && rm -rf node_modules \
    && yarn install --production=true --frozen-lockfile --non-interactive \
    && yarn cache clean \
    && rm -rf /tmp/yarn /root/.npm \
    && test "$(node --version)" = "v24.24.0" \
    && ! command -v curl \
    && test -z "$(find /usr /opt /var/www \( -type f -o -type l \) -name 'libcurl*.so*' -print)" \
    && ! command -v python3 \
    && ! command -v supervisord \
    && dpkg-query -W -f='${db:Status-Status}\n' systemd-standalone-tmpfiles | grep -qx installed \
    && ! dpkg-query -W -f='${db:Status-Status}\n' systemd 2>/dev/null | grep -qx installed \
    && ! command -v mount \
    && ! command -v umount

RUN mkdir -p logs tex_logs tmp www/_cache www/_error /var/run/php-fpm \
    && chown -R www-data:www-data logs tex_logs tmp www/_cache www/_error /var/run/php-fpm \
    && chmod 0750 logs tex_logs tmp www/_cache www/_error /var/run/php-fpm

RUN cp config.php.dist config.php \
    && /opt/texlive/bin/latex --version \
    && /opt/texlive/bin/dvisvgm --version \
    && /opt/texlive/bin/kpsewhich CJKutf8.sty esvect.sty tikz.sty
RUN cp docker/nginx.conf /etc/nginx/nginx.conf \
    && nginx -t -c /etc/nginx/nginx.conf
RUN cp docker/www.conf /etc/php/8.4/fpm/pool.d/www.conf \
    && cp docker/www-tex.conf /etc/php/8.4/fpm/pool.d/www-tex.conf \
    && php-fpm8.4 -t --fpm-config /etc/php/8.4/fpm/pool.d/www.conf \
    && php-fpm8.4 -t --fpm-config /etc/php/8.4/fpm/pool.d/www-tex.conf

ENTRYPOINT [ "/usr/bin/tini", "--", "/var/www/i.upmath.me/docker/entrypoint.sh" ]
