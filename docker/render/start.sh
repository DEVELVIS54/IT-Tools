#!/bin/sh
# Demarrage du service Render : migrations, donnees de demo (1re fois), caches, serveur.
set -e

php artisan migrate --force

# Premier demarrage : remplit le catalogue et cree le compte admin (ADMIN_EMAIL / ADMIN_PASSWORD)
if [ "${SEED_ON_FIRST_BOOT:-true}" = "true" ]; then
    COUNT=$(php artisan tinker --execute='echo \App\Models\Product::count();' 2>/dev/null | tail -n 1)
    if [ "$COUNT" = "0" ]; then
        echo "[start] Base vide : chargement des donnees de demonstration."
        php artisan db:seed --force
    fi
fi

# Neutralise un admin qui aurait encore le mot de passe par defaut du depot public
php artisan admin:secure-default || true

php artisan config:cache
php artisan route:cache
php artisan event:cache || true
php artisan view:cache || true

echo "[start] Demarrage sur le port ${PORT}."
# Les commandes ci-dessus tournent en root ; Apache sert le site en www-data
chown -R www-data:www-data storage bootstrap/cache
exec apache2-foreground
