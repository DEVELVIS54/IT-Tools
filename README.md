# IT Tools

Site e-commerce de matériel informatique (projet d'apprentissage) : Angular 22, Laravel 13, MySQL, MongoDB, Reverb, FedaPay sandbox.

## Démarrer

```bash
docker compose up -d
```

| Service | URL |
|---|---|
| Site (Angular) | http://localhost:4200 |
| API (Laravel) | http://localhost:8000/api/v1/health |
| Santé Laravel | http://localhost:8000/up |
| Mailpit (e-mails) | http://localhost:8025 |
| Reverb (WebSocket) | ws://localhost:8080 |
| MySQL (Workbench) | localhost:3307 · it_tools / it_tools_secret |
| MongoDB (Compass) | mongodb://localhost:27018 |

## Comptes de démonstration

| Rôle | E-mail | Mot de passe |
|---|---|---|
| Admin | admin@ittools.test | Admin@12345 |
| Client | client@ittools.test | Client@12345 |

## Commandes utiles

```bash
docker compose exec backend php artisan migrate:fresh --seed
docker compose exec backend php artisan tinker
docker compose logs -f backend
docker compose down
```

## Structure

- `backend/` : API Laravel (routes sous `/api/v1`)
- `frontend/` : application Angular
- `docker/` : images Docker
- `docs/` : schéma de la base, décisions techniques (ADR)
