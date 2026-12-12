# =====================================================================
#  IT Tools - J10 - Script 18 : mise en ligne (un seul serveur Docker)
#  Ecrit les fichiers de PRODUCTION dans le projet et les versionne.
#  N'installe RIEN sur ta machine : le deploiement se fait ensuite sur
#  le serveur, en suivant GUIDE-DEPLOIEMENT.md.
#  Lancement :  ittrun 18
# =====================================================================
param(
    [string]$Root = (Join-Path $env:USERPROFILE 'Projets\it-tools')
)
$ErrorActionPreference = 'Stop'

function Titre($t) { Write-Host "`n=== $t ===" -ForegroundColor Green }
function Info($t)  { Write-Host "  $t" -ForegroundColor Gray }
function Alerte($t){ Write-Host "  ! $t" -ForegroundColor Yellow }

function Write-Fichier {
    param([string]$Chemin, [string]$Contenu)
    $full = Join-Path $Root $Chemin
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $Contenu = $Contenu -replace "`r`n", "`n"
    if (-not $Contenu.EndsWith("`n")) { $Contenu += "`n" }
    [System.IO.File]::WriteAllText($full, $Contenu, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  ecrit : $Chemin" -ForegroundColor DarkGray
}

Titre "Verifications"
if (-not (Test-Path (Join-Path $Root 'backend\artisan'))) { throw "Projet introuvable dans $Root (-Root)." }
Set-Location $Root
Info "Projet : $Root"

Titre "Branche feature/deploiement"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -q -m "chore: modifications locales avant J10" }
git checkout -q develop
git show-ref --verify --quiet refs/heads/feature/deploiement
if ($LASTEXITCODE -eq 0) { git checkout -q feature/deploiement } else { git checkout -q -b feature/deploiement }
Info "Branche : $(git branch --show-current)"

# =====================================================================
Titre "Fichiers de production"
# =====================================================================
Write-Fichier 'docker-compose.prod.yml' @'
# =====================================================================
#  IT Tools - Production (un seul serveur Docker)
#  Tout derriere Caddy (HTTPS automatique) sur un seul domaine :
#    https://DOMAINE/            -> frontend Angular (nginx)
#    https://DOMAINE/api, /sanctum, /broadcasting, /storage -> Laravel
#    wss://DOMAINE/app/...       -> Reverb (WebSocket)
#  Les bases ne sont PAS exposees a l'exterieur (acces interne uniquement).
# =====================================================================
name: it-tools-prod

x-php: &php
  build:
    context: .
    dockerfile: docker/php/Dockerfile.prod
  image: it-tools/app:prod
  restart: unless-stopped
  env_file:
    - ./backend/.env.production
  volumes:
    - app_storage:/var/www/html/storage/app/public
  depends_on:
    mysql:
      condition: service_healthy
    mongodb:
      condition: service_healthy

services:
  caddy:
    image: caddy:2.8-alpine
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    environment:
      DOMAIN: ${DOMAIN:-localhost}
    volumes:
      - ./docker/caddy/Caddyfile:/etc/caddy/Caddyfile:ro
      - caddy_data:/data
      - caddy_config:/config
    depends_on:
      - backend
      - frontend
      - reverb

  frontend:
    build:
      context: .
      dockerfile: docker/frontend/Dockerfile.prod
    image: it-tools/frontend:prod
    restart: unless-stopped
    depends_on:
      - backend

  backend:
    <<: *php
    environment:
      PHP_CLI_SERVER_WORKERS: 4
    entrypoint: ["/usr/local/bin/entrypoint.prod.sh"]

  reverb:
    <<: *php
    pull_policy: never
    entrypoint: ["php", "artisan", "reverb:start", "--host=0.0.0.0", "--port=8080"]
    depends_on:
      - backend

  queue:
    <<: *php
    pull_policy: never
    entrypoint: ["php", "artisan", "queue:work", "--tries=3", "--backoff=5"]
    depends_on:
      - backend

  scheduler:
    <<: *php
    pull_policy: never
    entrypoint: ["php", "artisan", "schedule:work"]
    depends_on:
      - backend

  mysql:
    image: mysql:8.4
    restart: unless-stopped
    environment:
      MYSQL_DATABASE: it_tools
      MYSQL_USER: it_tools
      MYSQL_PASSWORD: it_tools_prod_secret
      MYSQL_ROOT_PASSWORD: root_prod_secret
    volumes:
      - mysql_data:/var/lib/mysql
    healthcheck:
      test: ["CMD", "mysqladmin", "ping", "-h", "127.0.0.1", "-uroot", "-proot_prod_secret"]
      interval: 10s
      timeout: 5s
      retries: 30

  mongodb:
    image: mongo:8.0
    restart: unless-stopped
    volumes:
      - mongo_data:/data/db
    healthcheck:
      test: ["CMD", "mongosh", "--quiet", "--eval", "db.adminCommand('ping')"]
      interval: 10s
      timeout: 5s
      retries: 30

volumes:
  mysql_data:
  mongo_data:
  app_storage:
  caddy_data:
  caddy_config:
'@

Write-Fichier 'docker/php/Dockerfile.prod' @'
# Image applicative Laravel pour la production.
# Contient le code + les dependances (composer --no-dev). Sert d'image
# commune aux services backend, reverb, queue et scheduler.
FROM php:8.4-cli-bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        git unzip curl pkg-config libssl-dev libzip-dev libicu-dev \
        libpng-dev libjpeg62-turbo-dev libwebp-dev libfreetype6-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp \
    && docker-php-ext-install -j"$(nproc)" pdo_mysql zip intl gd bcmath pcntl exif opcache \
    && pecl install mongodb \
    && docker-php-ext-enable mongodb \
    && rm -rf /var/lib/apt/lists/* /tmp/pear

COPY --from=composer:2.8 /usr/bin/composer /usr/bin/composer
COPY docker/php/php.prod.ini /usr/local/etc/php/conf.d/it-tools.ini

ENV COMPOSER_ALLOW_SUPERUSER=1
RUN git config --global --add safe.directory '*'

WORKDIR /var/www/html

# Code source + dependances de production
COPY backend/ /var/www/html/
RUN composer install --no-dev --optimize-autoloader --no-interaction --no-progress \
    && mkdir -p storage/framework/cache storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && chmod -R 775 storage bootstrap/cache

COPY docker/php/entrypoint.prod.sh /usr/local/bin/entrypoint.prod.sh
RUN chmod +x /usr/local/bin/entrypoint.prod.sh

EXPOSE 8000
'@

Write-Fichier 'docker/php/php.prod.ini' @'
memory_limit = 512M
upload_max_filesize = 10M
post_max_size = 12M
max_execution_time = 120
date.timezone = UTC
expose_php = Off

opcache.enable = 1
opcache.enable_cli = 0
opcache.validate_timestamps = 0
opcache.memory_consumption = 128
opcache.max_accelerated_files = 20000
'@

Write-Fichier 'docker/php/entrypoint.prod.sh' @'
#!/bin/sh
# Entree du conteneur backend en production.
# Attend MySQL, applique les migrations, met en cache la config, puis sert l'API.
set -e

echo "[entrypoint] Attente de la base MySQL (${DB_HOST}:${DB_PORT})..."
until php -r '$h=getenv("DB_HOST");$p=(int)getenv("DB_PORT");exit(@fsockopen($h,$p)?0:1);' 2>/dev/null; do
    sleep 2
done
echo "[entrypoint] MySQL prete."

php artisan migrate --force
php artisan storage:link 2>/dev/null || true

# Caches de production (config, routes, evenements, vues)
php artisan config:cache
php artisan route:cache
php artisan event:cache 2>/dev/null || true
php artisan view:cache 2>/dev/null || true

echo "[entrypoint] Demarrage du serveur HTTP sur le port 8000."
exec php artisan serve --host=0.0.0.0 --port=8000
'@

Write-Fichier 'docker/frontend/Dockerfile.prod' @'
# Build Angular en mode production, puis service des fichiers statiques par nginx.
FROM node:24-bookworm-slim AS build
WORKDIR /app
COPY frontend/package*.json ./
RUN npm ci
COPY frontend/ ./
RUN npx ng build

FROM nginx:1.27-alpine
COPY docker/frontend/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist/it-tools-front/browser /usr/share/nginx/html
EXPOSE 80
'@

Write-Fichier 'docker/frontend/nginx.conf' @'
# nginx du frontend : sert l'application Angular et renvoie toutes les routes
# inconnues vers index.html (routage cote client). L'API n'est PAS servie ici,
# c'est Caddy qui route /api vers Laravel.
server {
    listen 80;
    server_name _;
    root /usr/share/nginx/html;
    index index.html;

    # Fichiers avec empreinte (hash) : cache long
    location ~* \.(?:js|css|woff2?|png|jpe?g|webp|svg|ico)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files $uri =404;
    }

    # Routage SPA
    location / {
        try_files $uri $uri/ /index.html;
    }

    # index.html jamais mis en cache
    location = /index.html {
        add_header Cache-Control "no-store";
    }
}
'@

Write-Fichier 'docker/caddy/Caddyfile' @'
# Reverse proxy unique. HTTPS automatique (Let's Encrypt) des qu'un vrai
# domaine est fourni via la variable DOMAIN. Sinon (localhost), Caddy sert
# en HTTPS avec un certificat local pour les tests.
{$DOMAIN:localhost} {
	encode zstd gzip

	# WebSocket Reverb (le client se connecte a wss://DOMAINE/app/<cle>)
	handle /app/* {
		reverse_proxy reverb:8080
	}

	# API Laravel + authentification Sanctum + diffusion + fichiers publics
	@backend path /api/* /sanctum/* /broadcasting/* /storage/* /up
	handle @backend {
		reverse_proxy backend:8000
	}

	# Tout le reste : application Angular
	handle {
		reverse_proxy frontend:80
	}
}
'@

Write-Fichier 'backend/.env.production.example' @'
# =====================================================================
#  Configuration de PRODUCTION (a copier en backend/.env.production)
#  Sur le serveur :  cp backend/.env.production.example backend/.env.production
#  puis remplir APP_KEY et les cles FedaPay, et ajuster APP_URL/domaine.
# =====================================================================

APP_NAME="IT Tools"
APP_ENV=production
APP_KEY=
APP_DEBUG=false

# Mettre l'URL publique complete du site (le meme domaine pour tout)
APP_URL=https://exemple.com
FRONTEND_URL=https://exemple.com

APP_LOCALE=fr
APP_FALLBACK_LOCALE=en
APP_FAKER_LOCALE=fr_FR

APP_MAINTENANCE_DRIVER=file
BCRYPT_ROUNDS=12

LOG_CHANNEL=stack
LOG_STACK=single
LOG_LEVEL=warning

# --- Base MySQL (interne au reseau Docker : hote = nom du service) ---
DB_CONNECTION=mysql
DB_HOST=mysql
DB_PORT=3306
DB_DATABASE=it_tools
DB_USERNAME=it_tools
# Doit correspondre a MYSQL_PASSWORD dans docker-compose.prod.yml
DB_PASSWORD=it_tools_prod_secret

# --- Base MongoDB (interne) ---
MONGODB_URI=mongodb://mongodb:27017
MONGODB_DATABASE=it_tools

# --- Sessions / cookies : un seul domaine, cookies securises en HTTPS ---
SESSION_DRIVER=database
SESSION_LIFETIME=120
SESSION_ENCRYPT=false
SESSION_PATH=/
# Mettre le domaine (sans https://). Laisser vide/null si vous utilisez sslip.io
SESSION_DOMAIN=exemple.com
SESSION_SECURE_COOKIE=true
SESSION_SAME_SITE=lax
# Domaine(s) autorise(s) pour l'auth SPA Sanctum (sans https://)
SANCTUM_STATEFUL_DOMAINS=exemple.com

BROADCAST_CONNECTION=reverb
FILESYSTEM_DISK=public
QUEUE_CONNECTION=database
CACHE_STORE=database

# --- E-mail : a remplacer par un vrai SMTP en production ---
MAIL_MAILER=log
MAIL_FROM_ADDRESS="no-reply@exemple.com"
MAIL_FROM_NAME="${APP_NAME}"

# --- Reverb (WebSocket) ---
# Interne : le backend parle a Reverb par le reseau Docker.
REVERB_APP_ID=ittools
REVERB_APP_KEY=ittools-key
REVERB_APP_SECRET=ittools-secret
REVERB_HOST=reverb
REVERB_PORT=8080
REVERB_SCHEME=http
REVERB_SERVER_HOST=0.0.0.0
REVERB_SERVER_PORT=8080

# --- Paiement FedaPay : coller vos cles (sandbox puis live) ---
FEDAPAY_ENVIRONMENT=sandbox
FEDAPAY_PUBLIC_KEY=
FEDAPAY_SECRET_KEY=
FEDAPAY_WEBHOOK_SECRET=

# --- Compte administrateur cree par le seeder ---
ADMIN_EMAIL=admin@exemple.com
ADMIN_PASSWORD=ChangezMoi@2026
'@

Write-Fichier 'backend/bootstrap/app.php' @'
<?php

use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        channels: __DIR__.'/../routes/channels.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        // Derriere le reverse proxy Caddy (qui termine le HTTPS) : on fait
        // confiance aux en-tetes X-Forwarded-* pour que Laravel sache que la
        // requete est en https (URLs, cookies securises, Sanctum).
        $middleware->trustProxies(at: '*');

        // Authentification SPA par cookie (Sanctum) + protection CSRF
        $middleware->statefulApi();
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        // Toujours du JSON pour l'API
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson()
        );
    })->create();
'@

Write-Fichier 'frontend/src/environments/environment.ts' @'
export const environment = {
  production: true,
  apiUrl: '/api/v1',
  reverb: {
    key: 'ittools-key',
    // Meme domaine que le site : Caddy route wss://DOMAINE/app vers Reverb.
    host: typeof window !== 'undefined' ? window.location.hostname : 'localhost',
    port: 443,
    scheme: 'https' as 'http' | 'https',
  },
};
'@

# =====================================================================
Titre "Protection des secrets (.gitignore)"
# =====================================================================
$gitignore = Join-Path $Root '.gitignore'
if (-not (Test-Path $gitignore)) { New-Item -ItemType File -Path $gitignore | Out-Null }
$lignes = @(
    '',
    '# Production (secrets - ne jamais versionner)',
    '/.env',
    'backend/.env.production'
)
$contenu = Get-Content $gitignore -Raw -ErrorAction SilentlyContinue
if ($null -eq $contenu) { $contenu = '' }
foreach ($l in $lignes) {
    if ($l -ne '' -and $contenu -notmatch [regex]::Escape($l)) {
        Add-Content -Path $gitignore -Value $l
        Info "ajoute a .gitignore : $l"
    }
}

Titre "Commit et fusion dans develop"
git add -A
git commit -q -m "feat: fichiers de deploiement production (Docker + Caddy) (J10)"
git checkout -q develop
git merge -q --no-ff feature/deploiement -m "Merge feature/deploiement dans develop"
Info "Fusionne dans develop."

Write-Host ""
Write-Host "  Fichiers de production crees et versionnes." -ForegroundColor Green
Write-Host ""
Write-Host "  PROCHAINE ETAPE : le deploiement se fait sur un serveur, pas ici." -ForegroundColor Cyan
Write-Host "  Ouvre GUIDE-DEPLOIEMENT.md (envoye dans le chat) et suis les etapes :" -ForegroundColor Cyan
Write-Host "    1. Obtenir un serveur (VPS) gratuit et installer Docker" -ForegroundColor Cyan
Write-Host "    2. Recuperer le code (git clone depuis ton GitHub)" -ForegroundColor Cyan
Write-Host "    3. Remplir backend/.env.production et le fichier .env (DOMAIN)" -ForegroundColor Cyan
Write-Host "    4. docker compose -f docker-compose.prod.yml up -d --build" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Astuce : pour TESTER la prod sur ta machine (Docker Desktop) :" -ForegroundColor Gray
Write-Host "    docker compose -f docker-compose.prod.yml up -d --build" -ForegroundColor Gray
Write-Host "    puis ouvre https://localhost (accepte le certificat local)" -ForegroundColor Gray
