# IT Tools — Guide de mise en ligne (J10)

Déploiement sur **un seul serveur Docker**. Le serveur fait tourner le même
`docker-compose` que ton local, mais en version production, derrière **Caddy**
qui gère le HTTPS tout seul.

Tout vit sur un seul domaine :

| Adresse | Sert |
|---|---|
| `https://ton-domaine/` | le site Angular |
| `https://ton-domaine/api/...` | l'API Laravel |
| `wss://ton-domaine/app/...` | le chat temps réel (Reverb) |

Les scripts (`ittrun 18`) ont déjà écrit tous les fichiers de prod dans le projet.
Ce guide couvre ce qu'**aucun script ne peut faire à ta place** : créer le serveur
et lancer le déploiement.

---

## Étape 1 — Obtenir un serveur (VPS) gratuit

Il te faut une machine Linux accessible depuis Internet, avec **au moins 2 Go de
RAM** (on fait tourner MySQL + MongoDB + PHP + Node build).

**Recommandé : Oracle Cloud — « Always Free ».** Gratuit à vie, et la VM ARM
(Ampere) offre jusqu'à 4 cœurs / 24 Go de RAM — largement suffisant.

1. Crée un compte sur `cloud.oracle.com` (carte demandée pour vérification, non débitée sur le Free).
2. Crée une instance **Compute** : image **Ubuntu 22.04**, forme **VM.Standard.A1.Flex** (ARM), 2 cœurs / 6–12 Go.
3. Note l'**adresse IP publique** et télécharge la **clé SSH**.

Alternatives : Google Cloud (e2-micro Free), AWS (t2.micro 12 mois), ou un petit
VPS payant (~5 $/mois) chez Hetzner / Contabo / DigitalOcean si tu préfères.

### Ouvrir les ports 80 et 443

Deux niveaux de pare-feu à ouvrir (sinon le site est injoignable) :

1. **Côté fournisseur** : dans la « Security List » / « Firewall » du panneau Oracle,
   autorise le trafic entrant TCP sur **22** (SSH), **80** et **443**.
2. **Côté serveur** (les images Oracle bloquent par défaut) — une fois connecté en SSH :

   ```bash
   sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 80 -j ACCEPT
   sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 443 -j ACCEPT
   sudo netfilter-persistent save
   ```

---

## Étape 2 — Un nom de domaine (ou pas)

Caddy a besoin d'un nom d'hôte pour obtenir un certificat HTTPS.

- **Tu as un domaine** : crée un enregistrement **A** qui pointe vers l'IP du serveur
  (ex. `ittools.mondomaine.com → 203.0.113.5`).
- **Tu n'as pas de domaine** : utilise **sslip.io**, gratuit et sans inscription.
  Remplace les points de ton IP par des tirets :
  `203.0.113.5` → **`203-0-113-5.sslip.io`**. Caddy obtiendra quand même un vrai
  certificat pour cette adresse.

---

## Étape 3 — Installer Docker sur le serveur

Connecte-toi en SSH, puis :

```bash
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker $USER
# déconnecte-toi puis reconnecte-toi pour que le groupe prenne effet
```

Vérifie : `docker compose version` doit répondre.

---

## Étape 4 — Récupérer le code sur le serveur

Le plus simple : pousser ton projet sur GitHub depuis Windows, puis le cloner.

**Sur Windows** (dans le projet) :

```powershell
git push origin develop
```

**Sur le serveur** :

```bash
git clone https://github.com/DEVELVIS54/it-tools.git
cd it-tools
git checkout develop
```

> Si le dépôt est privé, utilise un *Personal Access Token* GitHub comme mot de passe,
> ou rends-le public le temps du clone.

---

## Étape 5 — Configurer les secrets sur le serveur

Deux fichiers à créer (ils ne sont **pas** versionnés, c'est voulu).

### 5.1 — Le domaine (fichier `.env` à la racine)

```bash
echo "DOMAIN=203-0-113-5.sslip.io" > .env     # mets ici TON domaine
```

### 5.2 — La config de l'application

```bash
cp backend/.env.production.example backend/.env.production
nano backend/.env.production
```

Renseigne au minimum :

| Variable | Valeur |
|---|---|
| `APP_URL` et `FRONTEND_URL` | `https://ton-domaine` |
| `SESSION_DOMAIN` | ton domaine **sans** `https://` (ex. `203-0-113-5.sslip.io`) |
| `SANCTUM_STATEFUL_DOMAINS` | idem, sans `https://` |
| `APP_KEY` | voir ci-dessous |
| `FEDAPAY_PUBLIC_KEY` / `FEDAPAY_SECRET_KEY` | tes clés FedaPay |
| `ADMIN_EMAIL` / `ADMIN_PASSWORD` | identifiants du compte admin |
| `MAIL_USERNAME` / `MAIL_PASSWORD` | identifiant et clé SMTP Brevo (*SMTP & API* → *SMTP*) |
| `MAIL_FROM_ADDRESS` | une adresse d'expéditeur **vérifiée dans Brevo** |

**Générer `APP_KEY`** (format attendu par Laravel) :

```bash
echo "base64:$(openssl rand -base64 32)"
```

Copie la ligne entière (y compris `base64:`) dans `APP_KEY=`.

**Tester l'envoi d'e-mails (Brevo)**, une fois le site lancé (étape 6) :

```bash
docker compose -f docker-compose.prod.yml exec backend php artisan tinker --execute="Mail::raw('Test IT Tools', fn (\$m) => \$m->to('ton-adresse@exemple.com')->subject('Test Brevo'));"
```

Ce test envoie directement : une erreur d'identifiants s'affiche tout de suite.
Les e-mails du site (commande, mot de passe…) passent eux par la file d'attente :
s'ils n'arrivent pas, regarde `docker compose -f docker-compose.prod.yml logs queue`
et l'onglet *Logs* de Brevo. En local, les e-mails restent capturés par Mailpit.

---

## Étape 6 — Lancer le site

```bash
docker compose -f docker-compose.prod.yml up -d --build
```

Le premier `--build` prend quelques minutes (compilation du front, installation de
Composer). Le conteneur `backend` attend MySQL, applique **les migrations** et met
la config en cache automatiquement.

**Remplir le catalogue + créer l'admin** (une seule fois) :

```bash
docker compose -f docker-compose.prod.yml exec backend php artisan db:seed --force
```

Ouvre ensuite **`https://ton-domaine`** dans le navigateur. 🎉

---

## Étape 7 — Brancher le paiement FedaPay

Dans ton tableau de bord FedaPay, règle l'URL de **webhook** sur :

```
https://ton-domaine/api/v1/webhooks/fedapay
```

C'est l'adresse que FedaPay appellera pour confirmer les paiements. Commence en
`sandbox` (`FEDAPAY_ENVIRONMENT=sandbox`), puis passe en `live` quand tout marche.

---

## Commandes utiles

```bash
# Voir l'état des conteneurs
docker compose -f docker-compose.prod.yml ps

# Suivre les logs (ex. l'API)
docker compose -f docker-compose.prod.yml logs -f backend

# Tout redémarrer
docker compose -f docker-compose.prod.yml restart

# Tout arrêter
docker compose -f docker-compose.prod.yml down
```

### Mettre à jour le site après une modification

Depuis Windows : `git push origin develop`. Puis sur le serveur :

```bash
git pull
docker compose -f docker-compose.prod.yml up -d --build
```

Les migrations éventuelles s'appliquent toutes seules au redémarrage du backend.

---

## Tester la prod sur ta machine (facultatif)

Si Docker Desktop tourne sous Windows, tu peux lancer exactement la même pile
en local avant de toucher au serveur :

```powershell
cd $env:USERPROFILE\Desktop\it-tools
"DOMAIN=localhost" | Out-File -Encoding ascii .env
Copy-Item backend\.env.production.example backend\.env.production
# édite backend\.env.production : APP_KEY, SESSION_DOMAIN=localhost, SESSION_SECURE_COOKIE=false
docker compose -f docker-compose.prod.yml up -d --build
```

Ouvre `https://localhost` (accepte l'avertissement de certificat local).

---

## En cas de souci

| Symptôme | Piste |
|---|---|
| Page injoignable | ports 80/443 fermés (voir Étape 1), ou DNS pas encore propagé |
| « 419 / CSRF » à la connexion | `SESSION_DOMAIN` et `SANCTUM_STATEFUL_DOMAINS` doivent valoir ton domaine exact, sans `https://` |
| Certificat HTTPS absent | le domaine doit pointer vers l'IP **avant** le démarrage de Caddy ; `docker compose ... logs caddy` |
| Le chat ne se connecte pas | vérifier `logs reverb` ; le client passe par `wss://ton-domaine/app` |
| Images produits introuvables | lancer le seed (Étape 6) ; vérifier `logs backend` pour `storage:link` |
