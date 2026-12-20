FROM node:24.22.3-bookworm-slim AS assets
WORKDIR /src
RUN npm install -g pnpm@12.30.1
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile --ignore-scripts
COPY resources ./resources
COPY vite.config.js ./
RUN pnpm build

FROM php:8.6.1-cli-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends \
    libfreetype6-dev libjpeg62-turbo-dev libpng-dev libwebp-dev libavif-dev libzip-dev libicu-dev unzip \
    && docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp --with-avif \
    && docker-php-ext-install gd exif intl bcmath pdo_mysql zip \
    && apt-get clean
COPY --from=composer:2.11.4 /usr/bin/composer /usr/local/bin/composer
WORKDIR /srv/site
COPY composer.json composer.lock ./
RUN composer install --no-interaction --no-plugins --no-scripts --no-autoloader --prefer-dist
COPY . .
COPY --from=assets /src/public/build public/build
COPY --from=assets /src/bootstrap/ssr bootstrap/ssr
RUN mkdir -p bootstrap/cache storage/app storage/framework/cache/data storage/framework/views \
    storage/framework/sessions storage/logs storage/images public/images \
    && composer dump-autoload --optimize --no-plugins --no-scripts \
    && composer check-platform-reqs \
    && touch .isolated-test \
    && chown -R www-data:www-data bootstrap/cache storage public/images
USER www-data
RUN php tests/smoke.php
EXPOSE 8000
CMD ["sh", "docker/start.sh"]
