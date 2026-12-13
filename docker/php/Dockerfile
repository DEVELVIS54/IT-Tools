FROM php:8.4-cli-bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        git unzip curl pkg-config libssl-dev libzip-dev libicu-dev \
        libpng-dev libjpeg62-turbo-dev libwebp-dev libfreetype6-dev libpq-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp \
    && docker-php-ext-install -j"$(nproc)" pdo_mysql pdo_pgsql zip intl gd bcmath pcntl exif opcache \
    && pecl install mongodb \
    && docker-php-ext-enable mongodb \
    && rm -rf /var/lib/apt/lists/* /tmp/pear

COPY --from=composer:2.8 /usr/bin/composer /usr/bin/composer
COPY php.ini /usr/local/etc/php/conf.d/it-tools.ini

ENV COMPOSER_ALLOW_SUPERUSER=1
RUN git config --global --add safe.directory '*'

WORKDIR /var/www/html
