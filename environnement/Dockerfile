FROM node:24.22.3-bookworm-slim@sha256:873f586f3794f52281bd039bf02c048a0be08fde619338f9941bad1eb6b34530 AS assets
ARG TARGETARCH
ARG TARGETVARIANT
WORKDIR /src
RUN npm install -g pnpm@12.30.1
COPY code/package.json code/pnpm-lock.yaml code/pnpm-workspace.yaml ./
RUN --mount=type=cache,id=jdgenest-pnpm-${TARGETARCH}-${TARGETVARIANT},target=/pnpm/store,sharing=locked \
    pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store
COPY code/resources ./resources
COPY code/vite.config.js ./
RUN pnpm build

FROM php:8.6.1-fpm-trixie@sha256:ba5d9b9516dc9b342db27de11935ba71353f1246ee9fc764a9e5eaab7c1729d9 AS base
RUN apt-get update && apt-get install -y --no-install-recommends \
    libfreetype6-dev libjpeg62-turbo-dev libpng-dev libwebp-dev libavif-dev libzip-dev libicu-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp --with-avif \
    && docker-php-ext-install -j4 gd exif intl bcmath pdo_mysql zip \
    && rm -rf /var/lib/apt/lists/* /tmp/pear
WORKDIR /srv/site

FROM base AS extensions
RUN apt-get update && apt-get install -y --no-install-recommends libonig-dev \
    && docker-php-ext-install -j4 mbstring

RUN docker-php-ext-install -j4 pcntl

FROM base AS deps
ARG TARGETARCH
ARG TARGETVARIANT
COPY --from=composer:2.11.4@sha256:d301f89c4b4af25be5c735b80cac42e3caaa06c638006b10fa81ab39c4d92646 /usr/bin/composer /usr/local/bin/composer
COPY code/composer.json code/composer.lock ./
RUN --mount=type=cache,id=jdgenest-composer-${TARGETARCH}-${TARGETVARIANT},target=/tmp/composer-cache,sharing=locked \
    COMPOSER_CACHE_DIR=/tmp/composer-cache composer install --no-dev --no-interaction --no-plugins --no-scripts --no-autoloader --prefer-dist
COPY code/ ./
RUN composer dump-autoload --no-dev --optimize --no-plugins --no-scripts && composer check-platform-reqs --no-dev
COPY --from=assets /src/public/build public/build
COPY --from=assets /src/bootstrap/ssr bootstrap/ssr

FROM php:8.6.1-fpm-trixie@sha256:ba5d9b9516dc9b342db27de11935ba71353f1246ee9fc764a9e5eaab7c1729d9 AS site
WORKDIR /srv/site
RUN apt-get update && apt-get install -y --no-install-recommends \
    libonig5 libavif16 libfreetype6 libicu76 libjpeg62-turbo libpng16-16t64 libwebp7 libwebpdemux2 libwebpmux3 libzip5 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=extensions /usr/local/lib/php/extensions/ /usr/local/lib/php/extensions/
COPY --from=extensions /usr/local/etc/php/conf.d/ /usr/local/etc/php/conf.d/
COPY --from=deps /srv/site .
COPY environnement/config/php.ini /usr/local/etc/php/conf.d/zz-site.ini
COPY environnement/config/pool.conf /usr/local/etc/php-fpm.d/zzz-site.conf
RUN cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && mkdir -p bootstrap/cache/views storage/app storage/framework/cache/data storage/framework/views \
       storage/framework/sessions storage/logs storage/images public/images \
    && chown -R www-data:www-data bootstrap/cache storage public/images
USER www-data
COPY environnement/scripts/worker.sh /usr/local/bin/queue-worker
COPY environnement/scripts/health.php /srv/site/health.php
COPY environnement/scripts/start.sh /usr/local/bin/site-start
ENTRYPOINT ["sh","/usr/local/bin/site-start"]
CMD ["php-fpm","-F"]

FROM nginx:stable-alpine@sha256:83cc137be6094da4a311e2882a048eb15d463ff06250f4c05dd611d27468bdce AS web
COPY environnement/config/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=deps /srv/site/public /srv/site/public
