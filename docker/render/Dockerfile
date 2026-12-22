# =====================================================================
#  IT Tools - image unique pour Render (offre gratuite)
#  Un seul service : Laravel sert l'API ET l'application Angular compilee.
#  Base : Neon (PostgreSQL) + MongoDB Atlas. Temps reel : Pusher.
# =====================================================================

# --- 1. Compilation d'Angular ---------------------------------------
FROM node:24-bookworm-slim AS front
WORKDIR /app
COPY frontend/package*.json ./
RUN npm ci
COPY frontend/ ./
# Cles PUBLIQUES Pusher, fournies par Render au moment du build
ARG PUSHER_APP_KEY
ARG PUSHER_APP_CLUSTER
RUN sed -i "s/__PUSHER_APP_KEY__/${PUSHER_APP_KEY}/; s/__PUSHER_APP_CLUSTER__/${PUSHER_APP_CLUSTER}/" \
        src/environments/environment.render.ts \
    && npx ng build --configuration render

# --- 2. Image PHP / Laravel -----------------------------------------
FROM php:8.4-apache-bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        git unzip libzip-dev libicu-dev libpq-dev libssl-dev pkg-config \
        libpng-dev libjpeg62-turbo-dev libwebp-dev libfreetype6-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp \
    && docker-php-ext-install -j"$(nproc)" pdo_pgsql zip intl gd bcmath exif opcache \
    && pecl install mongodb \
    && docker-php-ext-enable mongodb \
    && rm -rf /var/lib/apt/lists/* /tmp/pear

COPY --from=composer:2.8 /usr/bin/composer /usr/bin/composer
COPY docker/php/php.prod.ini /usr/local/etc/php/conf.d/it-tools.ini
ENV COMPOSER_ALLOW_SUPERUSER=1

WORKDIR /var/www/html
COPY backend/ /var/www/html/
RUN composer install --no-dev --optimize-autoloader --no-interaction --no-progress \
    && mkdir -p storage/framework/cache storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && chmod -R 775 storage bootstrap/cache

# Application Angular dans public/ (index.html -> app.html, servi par routes/web.php)
COPY --from=front /app/dist/it-tools-front/browser/ /var/www/html/public/
RUN mv public/index.html public/app.html

COPY docker/render/apache.conf /etc/apache2/sites-available/000-default.conf
RUN a2enmod rewrite headers && : > /etc/apache2/ports.conf

COPY docker/render/start.sh /usr/local/bin/start.sh
RUN chmod +x /usr/local/bin/start.sh

# Render fournit le port dans $PORT
ENV PORT=10000
EXPOSE 10000
CMD ["/usr/local/bin/start.sh"]
