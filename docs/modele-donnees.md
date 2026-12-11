# Modèle de données IT Tools

MySQL est la seule source de vérité (commandes, produits, paiements). MongoDB ne stocke que des événements de navigation.

## MySQL

| Table | Rôle | Points clés |
|---|---|---|
| users | Clients et admins | role (client/admin), is_blocked, email_preferences, personalization_consent |
| password_reset_tokens, sessions | Auth Laravel | sessions en base |
| personal_access_tokens | Sanctum | créée par install:api |
| categories | 8 catégories | slug unique, position |
| brands | Marques | slug unique |
| products | Catalogue | prix en FCFA, prix barré, stock, seuil d'alerte, specs JSON, soft delete, index prix et catégorie |
| product_images | 3 tailles par photo | 400 / 800 / 1600 px |
| addresses | Adresses de livraison | is_default |
| favorites | Favoris | unique (user, produit) |
| carts, cart_items | Panier connecté ou invité | guest_token UUID, unique (panier, produit) |
| promo_codes | Codes promo | percent ou fixed, période, nombre d'utilisations |
| orders | Commandes | reference unique, statuts en_attente / payee / expediee / livree / annulee, adresse figée |
| order_items | Lignes | nom, SKU et prix copiés |
| payments | FedaPay | 1 par commande, fedapay_transaction_id unique |
| idempotency_keys | Anti double commande | unique (clé, user), empreinte sha256, expiration 24 h |
| conversations, messages | Chat client / admin | 1 conversation par client |
| settings | Paramètres admin | clé unique, valeur JSON |
| admin_logs | Journal d'activité | auteur, action, élément, changements |
| cache, jobs, failed_jobs | Laravel | cache et file d'attente en base |

## MongoDB

| Collection | Champs | Index |
|---|---|---|
| navigation_events | visitor_id, user_id, type, product_id, category_id, brand_id, query, created_at | visitor_id, user_id, product_id, type, TTL 180 jours sur created_at |

Types d'événements : view_product, view_category, search, add_to_cart.

## Relations

```
User 1-n Address · User 1-n Order · User 1-1 Cart · User n-n Product (favorites) · User 1-1 Conversation
Category 1-n Product · Brand 1-n Product · Product 1-n ProductImage
Cart 1-n CartItem · Order 1-n OrderItem · Order 1-1 Payment · Order n-1 PromoCode
Conversation 1-n Message · Message n-1 User (sender)
```
