#!/usr/bin/env bash
# Lance l'image Render comme en production et verifie les pages essentielles.
# Usage : smoke-test.sh IMAGE (PostgreSQL et MongoDB doivent ecouter sur localhost)
set -euo pipefail
B=http://localhost:10000

docker run -d --name site --network host --memory 512m \
  -e APP_ENV=production -e APP_DEBUG=false -e APP_KEY="base64:$(openssl rand -base64 32)" \
  -e APP_URL=$B -e FRONTEND_URL=$B -e SANCTUM_STATEFUL_DOMAINS=localhost:10000 \
  -e LOG_CHANNEL=stderr -e DB_CONNECTION=pgsql \
  -e DB_URL=postgresql://it_tools:it_tools_secret@127.0.0.1:5432/it_tools \
  -e MONGODB_URI=mongodb://127.0.0.1:27017 -e MONGODB_DATABASE=it_tools \
  -e SESSION_DRIVER=database -e CACHE_STORE=database -e QUEUE_CONNECTION=sync \
  -e SCHEDULE_ON_REQUEST=true -e BROADCAST_CONNECTION=null -e MAIL_MAILER=array \
  -e IMAGE_DISK=public "$1" >/dev/null
trap 'docker logs site 2>&1 | tail -60' ERR

for _ in $(seq 60); do curl -fs -o /dev/null $B/up && break; sleep 2; done

code() { # code attendu, chemin, options curl
  local attendu=$1 chemin=$2; shift 2
  local recu; recu=$(curl -s -o /dev/null -w '%{http_code}' "$@" "$B$chemin")
  echo "$chemin -> $recu"; [ "$recu" = "$attendu" ]
}
entete() { # chemin, motif
  echo "$1 : $2"; curl -s -D - -o /dev/null "$B$1" | tr -d '\r' | grep -iE "$2" >/dev/null
}

code 200 /up
code 200 /
code 200 /catalogue          # route Angular
code 200 /logo-it-tools.svg
code 200 /api/v1/products
code 403 /.htaccess
code 401 /api/v1/auth/me -H 'Accept: application/json'
code 400 /api/v1/webhooks/fedapay -X POST -H 'Accept: application/json' -d status=approved
entete / "^content-security-policy: .*script-src 'self'"
entete / '^x-frame-options: DENY$'
entete /logo-it-tools.svg '^x-content-type-options: nosniff$'

# Le CSP interdit les scripts dans la page : le build ne doit pas en contenir
if curl -s $B/ | grep -qE ' onload=|<script>'; then echo "Script en ligne dans app.html"; false; fi

# Session + CSRF : connexion avec le compte client de demonstration
J=$(mktemp)
curl -s -o /dev/null -c "$J" -H "Origin: $B" $B/sanctum/csrf-cookie
T=$(awk '$6=="XSRF-TOKEN"{print $7}' "$J" | sed 's/%3D/=/g')
code 200 /api/v1/auth/login -b "$J" -c "$J" -H "Origin: $B" -H "X-XSRF-TOKEN: $T" \
  -H 'Accept: application/json' -d email=client@ittools.test -d password=Client@12345

# 40 requetes simultanees sans erreur, dans 512 Mo
seq 40 | xargs -P 20 -I{} curl -fs -o /dev/null $B/api/v1/products
docker stats --no-stream --format 'Memoire : {{.MemUsage}}' site
echo "Image OK"
