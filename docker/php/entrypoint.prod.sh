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
