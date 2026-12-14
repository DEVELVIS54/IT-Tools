# Mettre IT Tools en ligne gratuitement (Render + Neon)

Tout est gratuit, sans date d'expiration et **sans carte bancaire**.

| Rôle | Service gratuit |
|---|---|
| Site Angular + API Laravel (un seul service) | **Render** (Web Service, Docker) |
| Base principale (PostgreSQL) | **Neon** |
| Historique de navigation (recommandations) | **MongoDB Atlas** (M0) |
| E-mails | **Brevo** (API HTTP : Render gratuit bloque le SMTP) |
| Chat en temps réel | **Pusher** (Channels, offre Sandbox) |
| Photos produits | **Backblaze B2** (compatible S3, 10 Go) |

> **Pas de keep-alive.** Le service s'endort après 15 min sans visite et se
> réveille en ~1 min à la visite suivante. C'est voulu : les heures Render
> gratuites (750 h/mois) sont partagées avec EASY CV et Immo-gestion, qui ont
> déjà leur keep-alive. Un keep-alive de plus suspendrait **tous** les sites.

## CI/CD : comment une modification arrive en ligne

```
feature/xxx ──merge──> develop ──merge──> main ──push──> GitHub
                                                          │
                                  GitHub Actions (CI) : tests backend + frontend
                                                          │
                                        tout est vert ? ──┴── oui ──> Render déploie
                                                                └─ non ──> rien ne change en ligne
```

- **CI** (`.github/workflows/ci.yml`) : à chaque push sur `main`, `develop` ou
  `feature/**`, et à chaque pull request : les 93 tests Laravel (sur PostgreSQL et
  MongoDB) et les tests Angular, puis le build Angular en configuration Render.
  Résultats : onglet **Actions** du dépôt GitHub.
- **CD** (`render.yaml` : `branch: main` + `autoDeployTrigger: checksPass`) :
  Render ne déploie un commit de `main` **que si la CI a réussi**.
- **Mettre en ligne** = fusionner `develop` dans `main` puis pousser :

```powershell
git switch main
git merge develop
git push origin main
git switch develop
```

Ce qui change par rapport à Docker en local (déjà géré dans le code) :

- `QUEUE_CONNECTION=sync` : les e-mails partent pendant la requête (pas de worker).
- `SCHEDULE_ON_REQUEST=true` : l'annulation des commandes non payées est lancée
  pendant les requêtes, au plus toutes les 5 min (pas de planificateur).
- Les photos produits vont sur B2 : le disque Render est effacé à chaque redémarrage.

---

## Étape 1 — Neon (PostgreSQL)

1. [console.neon.tech](https://console.neon.tech) → **New project** `it-tools`,
   région **AWS Europe Central (Frankfurt)** (la même que Render).
2. **Connect** → copie la chaîne de connexion **directe** (décoche *Connection pooling*) :
   `postgresql://...@ep-....eu-central-1.aws.neon.tech/neondb?sslmode=require`
3. Garde-la pour `DB_URL`.

## Étape 2 — MongoDB Atlas

1. [cloud.mongodb.com](https://cloud.mongodb.com) → **Create** → **M0 Free**,
   fournisseur AWS, région **Frankfurt (eu-central-1)**.
2. **Database Access** : crée un utilisateur (mot de passe sans caractères spéciaux, c'est plus simple).
3. **Network Access** : ajoute `0.0.0.0/0` (Render n'a pas d'IP fixe en gratuit).
4. **Connect → Drivers** : copie l'URI `mongodb+srv://...` pour `MONGODB_URI`.

## Étape 3 — Pusher (chat en temps réel)

1. [dashboard.pusher.com](https://dashboard.pusher.com) → **Channels** → **Create app** `it-tools`,
   cluster **eu**.
2. **App Keys** : note `app_id`, `key`, `secret`, `cluster`.

## Étape 4 — Backblaze B2 (photos produits)

1. [backblaze.com](https://www.backblaze.com/sign-up/cloud-storage) → **Create a Bucket** :
   nom unique (ex. `it-tools-photos-elvis`), **Files in Bucket: Public**.
2. Note l'**Endpoint** affiché sous le bucket (ex. `s3.eu-central-003.backblazeb2.com`)
   et la région (`eu-central-003`).
3. **Application Keys** → **Add a New Application Key**, limitée à ce bucket,
   *Read and Write*. Note `keyID` et `applicationKey` (affichée une seule fois).

Valeurs pour Render :

| Variable | Valeur |
|---|---|
| `AWS_ACCESS_KEY_ID` | keyID |
| `AWS_SECRET_ACCESS_KEY` | applicationKey |
| `AWS_DEFAULT_REGION` | `eu-central-003` |
| `AWS_BUCKET` | nom du bucket |
| `AWS_ENDPOINT` | `https://s3.eu-central-003.backblazeb2.com` |
| `AWS_URL` | `https://NOM-DU-BUCKET.s3.eu-central-003.backblazeb2.com` |

## Étape 5 — Brevo

- Clé **API v3** (`xkeysib-...`) : *SMTP & API* → onglet **API Keys**.
  ⚠️ Pas la clé SMTP : avec elle, Brevo répond 401.
- `MAIL_FROM_ADDRESS` : un expéditeur **validé** dans Brevo (*Senders*).

## Étape 6 — Créer le service Render

1. Pousse `main` **et** `develop` sur GitHub (voir « CI/CD » plus haut) et vérifie
   dans l'onglet **Actions** que la CI est au vert sur `main`.
2. [dashboard.render.com](https://dashboard.render.com) → **New** → **Blueprint** →
   choisis le dépôt. Render lit `render.yaml` et crée le service `it-tools`.
3. Render demande les variables marquées « à saisir ». Avant de les avoir toutes,
   tu peux noter l'adresse du service (ex. `https://it-tools-xxxx.onrender.com`).

| Variable | Valeur |
|---|---|
| `APP_KEY` | voir ci-dessous |
| `APP_URL` et `FRONTEND_URL` | `https://it-tools-xxxx.onrender.com` |
| `SANCTUM_STATEFUL_DOMAINS` | `it-tools-xxxx.onrender.com` (**sans** `https://`) |
| `DB_URL` | chaîne Neon (étape 1) |
| `MONGODB_URI` | URI Atlas (étape 2) |
| `PUSHER_APP_ID` / `KEY` / `SECRET` / `CLUSTER` | étape 3 |
| `AWS_...` | étape 4 |
| `BREVO_API_KEY`, `MAIL_FROM_ADDRESS` | étape 5 |
| `ADMIN_EMAIL`, `ADMIN_PASSWORD` | ton compte admin (mot de passe solide) |
| `FEDAPAY_*` | facultatif : sans clé, le paiement est **simulé** (parfait pour une démo) |

**Générer `APP_KEY`** (PowerShell) :

```powershell
$b = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); "base64:" + [Convert]::ToBase64String($b)
```

Copie la ligne entière, `base64:` compris.

4. **Apply** : le premier build prend ~10 min (Angular + Composer).
   Au premier démarrage, le service applique les migrations et, la base étant vide,
   **charge le catalogue de démonstration et crée ton compte admin**.

> `PUSHER_APP_KEY` et `PUSHER_APP_CLUSTER` servent aussi au **build** d'Angular.
> Si tu les modifies plus tard : *Manual Deploy* → **Clear build cache & deploy**.

## Étape 7 — Vérifier

- `https://it-tools-xxxx.onrender.com/up` → page « Application up ».
- `https://it-tools-xxxx.onrender.com/api/v1/health` → `mysql: true` (base SQL) et `mongodb: true`.
- Connexion admin, ajout d'une photo produit (vérifie qu'elle apparaît dans le bucket B2).
- Inscription d'un compte avec ton adresse : l'e-mail de vérification doit arriver.
- Chat : ouvre le site en client et l'admin dans un autre navigateur, échange un message.

Si FedaPay est configuré, déclare le webhook :
`https://it-tools-xxxx.onrender.com/api/v1/webhooks/fedapay`.

## En cas de problème

- **Logs** : Render → service → **Logs** (Laravel écrit dans la sortie standard).
- **Page blanche au réveil** : normal pendant ~1 min, le service redémarre.
- **E-mails 401** : c'est la clé SMTP qui a été collée au lieu de la clé API `xkeysib-`.
- **Connexion impossible (419 / déconnecté)** : vérifie `SANCTUM_STATEFUL_DOMAINS`
  (sans `https://`) et `APP_URL` (avec `https://`).
