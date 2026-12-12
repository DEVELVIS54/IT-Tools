# =====================================================================
#  IT Tools - J8 (suite) - Script 15 : ecrans admin (Angular)
#  - Tableau de bord : indicateurs + graphique des ventes (SVG) + top 5
#  - Commandes : liste filtrable + detail (modale) + changement de statut
#  - Clients : liste, fiche, blocage/deblocage
#  - Paiements : liste filtrable
#  Prerequis : script 14 (back-end admin) passe et fusionne.
#  Lancement :  ittrun 15
# =====================================================================
param(
    [string]$Root = (Join-Path $env:USERPROFILE 'Projets\it-tools')
)
$ErrorActionPreference = 'Stop'

function Titre($t) { Write-Host "`n=== $t ===" -ForegroundColor Green }
function Info($t)  { Write-Host "  $t" -ForegroundColor Gray }
function Alerte($t){ Write-Host "  ! $t" -ForegroundColor Yellow }
function Check($quoi) { if ($LASTEXITCODE -ne 0) { throw "Echec : $quoi (code $LASTEXITCODE)" } }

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
if (-not (Test-Path (Join-Path $Root 'frontend\angular.json'))) { throw "Projet Angular introuvable dans $Root (-Root)." }
Set-Location $Root
Info "Projet : $Root"

Titre "Branche feature/admin-ui"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -q -m "chore: modifications locales avant J8 (UI)" }
git checkout -q develop; Check "git checkout develop"
git show-ref --verify --quiet refs/heads/feature/admin-ui
if ($LASTEXITCODE -eq 0) { git checkout -q feature/admin-ui } else { git checkout -q -b feature/admin-ui }
Check "branche"
Info "Branche : $(git branch --show-current)"

# =====================================================================
Titre "Fichiers Angular"
# =====================================================================
Write-Fichier 'frontend/src/app/admin/admin-layout/admin-layout.html' @'
<div class="admin-shell">
  <nav class="admin-nav">
    <a routerLink="/admin" class="brand">IT Tools · Admin</a>
    <div class="links">
      <a routerLink="/admin" routerLinkActive="active" [routerLinkActiveOptions]="{ exact: true }">Tableau de bord</a>
      <a routerLink="/admin/commandes" routerLinkActive="active">Commandes</a>
      <a routerLink="/admin/produits" routerLinkActive="active">Produits</a>
      <a routerLink="/admin/categories" routerLinkActive="active">Catégories</a>
      <a routerLink="/admin/clients" routerLinkActive="active">Clients</a>
      <a routerLink="/admin/paiements" routerLinkActive="active">Paiements</a>
      <a routerLink="/admin/messages" routerLinkActive="active">Messages</a>
    </div>
    <div class="right">
      <a routerLink="/" class="voir-site">Voir le site</a>
      <button type="button" class="link" (click)="logout()">Déconnexion</button>
    </div>
  </nav>

  <main class="admin-content">
    <router-outlet />
  </main>
</div>
'@

Write-Fichier 'frontend/src/app/admin/admin-layout/admin-layout.scss' @'
.admin-shell {
  min-height: 100vh;
  background: var(--itt-white);
}

.admin-nav {
  display: flex;
  align-items: center;
  gap: 24px;
  padding: 0 clamp(16px, 3vw, 32px);
  height: 60px;
  background: var(--itt-dark);
  color: #fff;
  position: sticky;
  top: 0;
  z-index: 10;

  .brand {
    font-weight: 800;
  }

  .links {
    display: flex;
    gap: 6px;
    flex: 1;

    a {
      padding: 8px 14px;
      border-radius: var(--itt-radius-pill);
      color: #c7cdd4;
      font-weight: 600;
      font-size: 0.92rem;

      &:hover {
        color: #fff;
      }

      &.active {
        background: rgba(255, 255, 255, 0.12);
        color: #fff;
      }
    }
  }

  .right {
    display: flex;
    align-items: center;
    gap: 16px;
    font-size: 0.9rem;

    .voir-site {
      color: #c7cdd4;
    }

    .link {
      background: none;
      border: none;
      color: #c7cdd4;
      font-weight: 600;

      &:hover {
        color: #fff;
      }
    }
  }
}

.admin-content {
  padding: clamp(20px, 3vw, 36px);
  max-width: 1200px;
  margin: 0 auto;
}

@media (max-width: 720px) {
  .admin-nav {
    gap: 12px;
    overflow-x: auto;

    .links a {
      padding: 6px 10px;
      font-size: 0.85rem;
    }

    .right .voir-site {
      display: none;
    }
  }
}
'@

Write-Fichier 'frontend/src/app/admin/admin-layout/admin-layout.ts' @'
import { Component, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';

@Component({
  selector: 'app-admin-layout',
  imports: [RouterOutlet, RouterLink, RouterLinkActive],
  templateUrl: './admin-layout.html',
  styleUrl: './admin-layout.scss',
})
export class AdminLayout {
  protected readonly auth = inject(AuthService);
  private readonly router = inject(Router);

  logout(): void {
    this.auth.logout().subscribe({ complete: () => void this.router.navigate(['/']) });
  }
}
'@

Write-Fichier 'frontend/src/app/admin/admin.routes.ts' @'
import { Routes } from '@angular/router';
import { AdminLayout } from './admin-layout/admin-layout';

/** Espace admin chargé à la demande (lazy loading). */
export const ADMIN_ROUTES: Routes = [
  {
    path: '',
    component: AdminLayout,
    children: [
      {
        path: '',
        loadComponent: () => import('./tableau-de-bord/tableau-de-bord').then((m) => m.TableauDeBord),
        title: 'Administration | IT Tools',
      },
      {
        path: 'produits',
        loadComponent: () => import('./produits/produits').then((m) => m.Produits),
        title: 'Produits | Admin IT Tools',
      },
      {
        path: 'produits/nouveau',
        loadComponent: () => import('./produit-form/produit-form').then((m) => m.ProduitForm),
        title: 'Nouveau produit | Admin IT Tools',
      },
      {
        path: 'produits/:id',
        loadComponent: () => import('./produit-form/produit-form').then((m) => m.ProduitForm),
        title: 'Modifier le produit | Admin IT Tools',
      },
      {
        path: 'commandes',
        loadComponent: () => import('./commandes-admin/commandes-admin').then((m) => m.CommandesAdmin),
        title: 'Commandes | Admin IT Tools',
      },
      {
        path: 'clients',
        loadComponent: () => import('./clients/clients').then((m) => m.Clients),
        title: 'Clients | Admin IT Tools',
      },
      {
        path: 'paiements',
        loadComponent: () => import('./paiements/paiements').then((m) => m.Paiements),
        title: 'Paiements | Admin IT Tools',
      },
      {
        path: 'messages',
        loadComponent: () => import('./messagerie/messagerie').then((m) => m.Messagerie),
        title: 'Messages | Admin IT Tools',
      },
      {
        path: 'categories',
        loadComponent: () => import('./categories/categories').then((m) => m.Categories),
        title: 'Catégories | Admin IT Tools',
      },
    ],
  },
];
'@

Write-Fichier 'frontend/src/app/admin/clients/clients.html' @'
<div class="page-head"><h1>Clients</h1></div>

@if (error()) { <p class="alert error">{{ error() }}</p> }

<div class="toolbar">
  <input type="search" placeholder="Nom, e-mail…" [(ngModel)]="recherche" (ngModelChange)="filtrer()" />
  <select [(ngModel)]="bloques" (ngModelChange)="filtrer()">
    <option value="">Tous</option>
    <option value="1">Bloqués</option>
  </select>
</div>

@if (page(); as p) {
  @if (p.items.length === 0) {
    <p class="empty">Aucun client.</p>
  } @else {
    <table>
      <thead><tr><th>Nom</th><th>E-mail</th><th>Commandes</th><th>Statut</th><th></th></tr></thead>
      <tbody>
        @for (c of p.items; track c.id) {
          <tr>
            <td>{{ c.full_name }}</td>
            <td>{{ c.email }}</td>
            <td>{{ c.orders_count }}</td>
            <td>
              @if (c.is_blocked) { <span class="tag bloque">Bloqué</span> }
              @else if (!c.email_verified) { <span class="tag">Non vérifié</span> }
              @else { <span class="tag on">Actif</span> }
            </td>
            <td>
              <div class="row-actions">
                <button type="button" (click)="ouvrir(c.id)">Fiche</button>
                <button type="button" [class.danger]="!c.is_blocked" (click)="basculerBlocage(c)">
                  {{ c.is_blocked ? 'Débloquer' : 'Bloquer' }}
                </button>
              </div>
            </td>
          </tr>
        }
      </tbody>
    </table>
    <div class="pagination">
      <button type="button" [disabled]="p.pagination.current_page <= 1" (click)="goTo(p.pagination.current_page - 1)">Précédent</button>
      <span>Page {{ p.pagination.current_page }} / {{ p.pagination.last_page }} · {{ p.pagination.total }}</span>
      <button type="button" [disabled]="p.pagination.current_page >= p.pagination.last_page" (click)="goTo(p.pagination.current_page + 1)">Suivant</button>
    </div>
  }
}

@if (detail(); as c) {
  <div class="modale" (click)="fermer()">
    <div class="modale-contenu" (click)="$event.stopPropagation()">
      <div class="modale-tete">
        <h2>{{ c.full_name }}</h2>
        <button type="button" (click)="fermer()" aria-label="Fermer">✕</button>
      </div>
      <p class="infos">{{ c.email }} · {{ c.phone || '—' }}</p>
      <p class="depense">Total dépensé : <strong>{{ fcfa(c.total_spent) }}</strong></p>
      <button type="button" class="btn" [class.btn-outline]="!c.is_blocked" [class.btn-primary]="c.is_blocked" (click)="basculerBlocage(c)">
        {{ c.is_blocked ? 'Débloquer ce compte' : 'Bloquer ce compte' }}
      </button>

      <h3>Commandes</h3>
      @if (c.orders.length === 0) {
        <p class="vide">Aucune commande.</p>
      } @else {
        <table class="mini">
          <tbody>
            @for (o of c.orders; track o.id) {
              <tr>
                <td>{{ o.reference }}</td>
                <td><span class="statut" [class]="statutClasse(o.status)">{{ o.status_label }}</span></td>
                <td class="r">{{ fcfa(o.total) }}</td>
              </tr>
            }
          </tbody>
        </table>
      }
    </div>
  </div>
}
'@

Write-Fichier 'frontend/src/app/admin/clients/clients.scss' @'
.tag.bloque {
  background: #fdecec;
  color: #a12f2f;
}

.statut {
  font-weight: 600;
  font-size: 0.82rem;

  &.en_attente { color: var(--itt-status-pending); }
  &.payee { color: var(--itt-status-paid); }
  &.expediee { color: var(--itt-status-shipped); }
  &.livree { color: var(--itt-status-delivered); }
  &.annulee { color: var(--itt-status-cancelled); }
}

.modale {
  position: fixed;
  inset: 0;
  background: rgba(17, 20, 24, 0.5);
  display: grid;
  place-items: center;
  z-index: 200;
  padding: 16px;
}

.modale-contenu {
  background: #fff;
  border-radius: var(--itt-radius);
  width: 100%;
  max-width: 480px;
  max-height: 90vh;
  overflow-y: auto;
  padding: 24px;

  h3 {
    margin: 20px 0 10px;
    font-size: 1rem;
  }
}

.modale-tete {
  display: flex;
  justify-content: space-between;
  align-items: center;

  h2 { margin: 0; font-size: 1.2rem; }
  button { background: none; border: none; font-size: 1.1rem; }
}

.infos {
  color: var(--itt-muted);
  margin: 6px 0;
}

.depense {
  margin: 10px 0 16px;
}

.mini td {
  padding: 6px 0;
  border-bottom: 1px solid var(--itt-border);

  &.r { text-align: right; }
}

.vide { color: var(--itt-muted); }
'@

Write-Fichier 'frontend/src/app/admin/clients/clients.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { AdminService } from '../../core/services/admin.service';
import { Customer, CustomerDetail } from '../../core/models/admin';
import { Paginated } from '../../core/models/catalog';
import { formatFcfa } from '../../shared/utils/format';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-clients',
  imports: [FormsModule],
  templateUrl: './clients.html',
  styleUrls: ['../admin.scss', './clients.scss'],
})
export class Clients implements OnInit {
  private readonly admin = inject(AdminService);
  protected readonly fcfa = formatFcfa;

  protected readonly page = signal<Paginated<Customer> | null>(null);
  protected readonly detail = signal<CustomerDetail | null>(null);
  protected readonly error = signal('');

  protected recherche = '';
  protected bloques = '';
  private currentPage = 1;

  ngOnInit(): void {
    this.charger();
  }

  charger(): void {
    this.admin.customers({ q: this.recherche, blocked: this.bloques, page: this.currentPage }).subscribe({
      next: (p) => this.page.set(p),
      error: (e) => this.error.set(extractApiError(e).message),
    });
  }

  filtrer(): void {
    this.currentPage = 1;
    this.charger();
  }

  goTo(p: number): void {
    this.currentPage = p;
    this.charger();
  }

  ouvrir(id: number): void {
    this.admin.customer(id).subscribe({ next: (c) => this.detail.set(c) });
  }

  fermer(): void {
    this.detail.set(null);
  }

  basculerBlocage(c: Customer | CustomerDetail): void {
    const nom = c.full_name;
    if (!confirm(`${c.is_blocked ? 'Débloquer' : 'Bloquer'} ${nom} ?`)) {
      return;
    }
    this.admin.toggleBlock(c.id).subscribe({
      next: () => {
        this.charger();
        if (this.detail()?.id === c.id) {
          this.ouvrir(c.id);
        }
      },
      error: (e) => this.error.set(extractApiError(e).message),
    });
  }

  statutClasse(status: string): string {
    return status;
  }
}
'@

Write-Fichier 'frontend/src/app/admin/commandes-admin/commandes-admin.html' @'
<div class="page-head"><h1>Commandes</h1></div>

@if (error()) { <p class="alert error">{{ error() }}</p> }

<div class="toolbar">
  <input type="search" placeholder="Référence, client…" [(ngModel)]="recherche" (ngModelChange)="filtrer()" />
  <select [(ngModel)]="statut" (ngModelChange)="filtrer()">
    <option value="">Tous les statuts</option>
    <option value="en_attente">En attente</option>
    <option value="payee">Payée</option>
    <option value="expediee">Expédiée</option>
    <option value="livree">Livrée</option>
    <option value="annulee">Annulée</option>
  </select>
</div>

@if (page(); as p) {
  @if (p.items.length === 0) {
    <p class="empty">Aucune commande.</p>
  } @else {
    <table>
      <thead><tr><th>Référence</th><th>Client</th><th>Total</th><th>Statut</th><th>Date</th><th></th></tr></thead>
      <tbody>
        @for (o of p.items; track o.id) {
          <tr>
            <td>{{ o.reference }}</td>
            <td>{{ o.client }}</td>
            <td>{{ fcfa(o.total) }}</td>
            <td><span class="statut" [class]="statutClasse(o.status)">● {{ o.status_label }}</span></td>
            <td>{{ o.created_at | date: 'dd/MM/yy HH:mm' }}</td>
            <td><button type="button" class="lien" (click)="ouvrir(o.id)">Détail</button></td>
          </tr>
        }
      </tbody>
    </table>
    <div class="pagination">
      <button type="button" [disabled]="p.pagination.current_page <= 1" (click)="goTo(p.pagination.current_page - 1)">Précédent</button>
      <span>Page {{ p.pagination.current_page }} / {{ p.pagination.last_page }} · {{ p.pagination.total }}</span>
      <button type="button" [disabled]="p.pagination.current_page >= p.pagination.last_page" (click)="goTo(p.pagination.current_page + 1)">Suivant</button>
    </div>
  }
}

@if (detail(); as o) {
  <div class="modale" (click)="fermer()">
    <div class="modale-contenu" (click)="$event.stopPropagation()">
      <div class="modale-tete">
        <h2>Commande {{ o.reference }}</h2>
        <button type="button" (click)="fermer()" aria-label="Fermer">✕</button>
      </div>
      <p class="statut-ligne">
        Statut : <span class="statut" [class]="statutClasse(o.status)">● {{ o.status_label }}</span>
        @if (o.payment_status) { · Paiement : {{ o.payment_status }} }
      </p>

      <div class="livraison">
        <strong>Livraison</strong><br />
        {{ o.shipping_address['full_name'] }} · {{ o.shipping_address['phone'] }}<br />
        {{ o.shipping_address['city'] }}@if (o.shipping_address['district']) {, {{ o.shipping_address['district'] }}}
      </div>

      <table class="lignes">
        <tbody>
          @for (item of o.items; track item.product_id) {
            <tr><td>{{ item.quantity }} × {{ item.product_name }}</td><td class="r">{{ fcfa(item.line_total) }}</td></tr>
          }
          <tr><td>Sous-total</td><td class="r">{{ fcfa(o.subtotal) }}</td></tr>
          @if (o.discount > 0) { <tr><td>Remise</td><td class="r">−{{ fcfa(o.discount) }}</td></tr> }
          <tr><td>Livraison</td><td class="r">{{ fcfa(o.shipping_fee) }}</td></tr>
          <tr class="total"><td>Total</td><td class="r">{{ fcfa(o.total) }}</td></tr>
        </tbody>
      </table>

      @if (actions(o.status).length) {
        <div class="actions">
          @for (a of actions(o.status); track a.value) {
            <button type="button" class="btn" [class.btn-primary]="a.value !== 'annulee'" [class.btn-outline]="a.value === 'annulee'" (click)="changerStatut(o, a.value)">
              {{ a.label }}
            </button>
          }
        </div>
      }
    </div>
  </div>
}
'@

Write-Fichier 'frontend/src/app/admin/commandes-admin/commandes-admin.scss' @'
.statut {
  font-weight: 600;
  font-size: 0.85rem;

  &.en_attente { color: var(--itt-status-pending); }
  &.payee { color: var(--itt-status-paid); }
  &.expediee { color: var(--itt-status-shipped); }
  &.livree { color: var(--itt-status-delivered); }
  &.annulee { color: var(--itt-status-cancelled); }
}

.lien {
  background: none;
  border: none;
  color: var(--itt-green);
  font-weight: 600;
  cursor: pointer;
}

.modale {
  position: fixed;
  inset: 0;
  background: rgba(17, 20, 24, 0.5);
  display: grid;
  place-items: center;
  z-index: 200;
  padding: 16px;
}

.modale-contenu {
  background: #fff;
  border-radius: var(--itt-radius);
  width: 100%;
  max-width: 520px;
  max-height: 90vh;
  overflow-y: auto;
  padding: 24px;
}

.modale-tete {
  display: flex;
  justify-content: space-between;
  align-items: center;

  h2 {
    margin: 0;
    font-size: 1.2rem;
  }

  button {
    background: none;
    border: none;
    font-size: 1.1rem;
  }
}

.statut-ligne {
  color: var(--itt-muted);
  margin: 8px 0 16px;
}

.livraison {
  background: var(--itt-grey-bg);
  border-radius: var(--itt-radius-sm);
  padding: 12px 14px;
  font-size: 0.9rem;
  margin-bottom: 16px;
}

.lignes {
  width: 100%;

  td {
    padding: 6px 0;
    border: none;

    &.r {
      text-align: right;
    }
  }

  .total td {
    font-weight: 800;
    border-top: 2px solid var(--itt-dark);
  }
}

.actions {
  display: flex;
  gap: 10px;
  margin-top: 20px;
  flex-wrap: wrap;
}
'@

Write-Fichier 'frontend/src/app/admin/commandes-admin/commandes-admin.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { DatePipe } from '@angular/common';
import { AdminService } from '../../core/services/admin.service';
import { AdminOrderRow } from '../../core/models/admin';
import { Order } from '../../core/models/shop';
import { Paginated } from '../../core/models/catalog';
import { formatFcfa } from '../../shared/utils/format';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-commandes-admin',
  imports: [FormsModule, DatePipe],
  templateUrl: './commandes-admin.html',
  styleUrls: ['../admin.scss', './commandes-admin.scss'],
})
export class CommandesAdmin implements OnInit {
  private readonly admin = inject(AdminService);
  protected readonly fcfa = formatFcfa;

  protected readonly page = signal<Paginated<AdminOrderRow> | null>(null);
  protected readonly detail = signal<Order | null>(null);
  protected readonly error = signal('');

  protected statut = '';
  protected recherche = '';
  private currentPage = 1;

  // Transitions autorisées depuis chaque statut
  private readonly transitions: Record<string, { value: string; label: string }[]> = {
    en_attente: [{ value: 'annulee', label: 'Annuler' }],
    payee: [
      { value: 'expediee', label: 'Marquer expédiée' },
      { value: 'annulee', label: 'Annuler' },
    ],
    expediee: [{ value: 'livree', label: 'Marquer livrée' }],
    livree: [],
    annulee: [],
  };

  ngOnInit(): void {
    this.charger();
  }

  charger(): void {
    this.admin.orders({ status: this.statut, q: this.recherche, page: this.currentPage }).subscribe({
      next: (p) => this.page.set(p),
      error: (e) => this.error.set(extractApiError(e).message),
    });
  }

  filtrer(): void {
    this.currentPage = 1;
    this.charger();
  }

  goTo(p: number): void {
    this.currentPage = p;
    this.charger();
  }

  ouvrir(id: number): void {
    this.admin.order(id).subscribe({ next: (o) => this.detail.set(o) });
  }

  fermer(): void {
    this.detail.set(null);
  }

  actions(status: string): { value: string; label: string }[] {
    return this.transitions[status] ?? [];
  }

  changerStatut(order: Order, status: string): void {
    let reason: string | undefined;
    if (status === 'annulee') {
      reason = prompt("Motif de l'annulation (facultatif) :") ?? undefined;
    }
    this.admin.updateOrderStatus(order.id, status, reason).subscribe({
      next: (o) => {
        this.detail.set(o);
        this.charger();
      },
      error: (e) => this.error.set(extractApiError(e).message),
    });
  }

  statutClasse(status: string): string {
    return status;
  }
}
'@

Write-Fichier 'frontend/src/app/admin/paiements/paiements.html' @'
<div class="page-head"><h1>Paiements</h1></div>

<div class="toolbar">
  <select [(ngModel)]="statut" (ngModelChange)="filtrer()">
    <option value="">Tous les statuts</option>
    <option value="pending">En attente</option>
    <option value="approved">Approuvé</option>
    <option value="declined">Refusé</option>
    <option value="canceled">Annulé</option>
    <option value="refunded">Remboursé</option>
  </select>
</div>

@if (page(); as p) {
  @if (p.items.length === 0) {
    <p class="empty">Aucun paiement.</p>
  } @else {
    <table>
      <thead><tr><th>Commande</th><th>Client</th><th>Montant</th><th>Statut</th><th>Transaction</th><th>Date</th></tr></thead>
      <tbody>
        @for (pay of p.items; track pay.id) {
          <tr>
            <td>{{ pay.reference }}</td>
            <td>{{ pay.client }}</td>
            <td>{{ fcfa(pay.amount) }}</td>
            <td><span class="paie" [class]="pay.status">{{ pay.status }}</span></td>
            <td class="tx">{{ pay.transaction_id }}</td>
            <td>{{ (pay.paid_at || pay.created_at) | date: 'dd/MM/yy HH:mm' }}</td>
          </tr>
        }
      </tbody>
    </table>
    <div class="pagination">
      <button type="button" [disabled]="p.pagination.current_page <= 1" (click)="goTo(p.pagination.current_page - 1)">Précédent</button>
      <span>Page {{ p.pagination.current_page }} / {{ p.pagination.last_page }} · {{ p.pagination.total }}</span>
      <button type="button" [disabled]="p.pagination.current_page >= p.pagination.last_page" (click)="goTo(p.pagination.current_page + 1)">Suivant</button>
    </div>
  }
}
'@

Write-Fichier 'frontend/src/app/admin/paiements/paiements.scss' @'
.paie {
  font-weight: 600;
  font-size: 0.82rem;
  text-transform: capitalize;

  &.approved { color: var(--itt-status-paid); }
  &.pending { color: var(--itt-status-pending); }
  &.declined,
  &.canceled { color: var(--itt-status-cancelled); }
  &.refunded { color: var(--itt-muted); }
}

.tx {
  font-family: monospace;
  font-size: 0.82rem;
  color: var(--itt-muted);
}
'@

Write-Fichier 'frontend/src/app/admin/paiements/paiements.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { DatePipe } from '@angular/common';
import { AdminService } from '../../core/services/admin.service';
import { PaymentRow } from '../../core/models/admin';
import { Paginated } from '../../core/models/catalog';
import { formatFcfa } from '../../shared/utils/format';

@Component({
  selector: 'app-paiements',
  imports: [FormsModule, DatePipe],
  templateUrl: './paiements.html',
  styleUrls: ['../admin.scss', './paiements.scss'],
})
export class Paiements implements OnInit {
  private readonly admin = inject(AdminService);
  protected readonly fcfa = formatFcfa;

  protected readonly page = signal<Paginated<PaymentRow> | null>(null);
  protected statut = '';
  private currentPage = 1;

  ngOnInit(): void {
    this.charger();
  }

  charger(): void {
    this.admin.payments({ status: this.statut, page: this.currentPage }).subscribe({ next: (p) => this.page.set(p) });
  }

  filtrer(): void {
    this.currentPage = 1;
    this.charger();
  }

  goTo(p: number): void {
    this.currentPage = p;
    this.charger();
  }
}
'@

Write-Fichier 'frontend/src/app/admin/tableau-de-bord/tableau-de-bord.html' @'
<div class="page-head"><h1>Tableau de bord</h1></div>

@if (loading()) {
  <p class="empty">Chargement…</p>
} @else if (data(); as d) {
  <div class="kpis">
    <div class="kpi"><span class="lbl">Ventes du jour</span><span class="val">{{ fcfa(d.today_sales) }}</span></div>
    <div class="kpi"><span class="lbl">Ventes du mois</span><span class="val">{{ fcfa(d.month_sales) }}</span></div>
    <div class="kpi"><span class="lbl">Commandes en attente</span><span class="val">{{ d.pending_orders }}</span></div>
    <div class="kpi alerte" [class.on]="d.out_of_stock > 0"><span class="lbl">Ruptures de stock</span><span class="val">{{ d.out_of_stock }}</span></div>
    <div class="kpi alerte" [class.on]="d.low_stock > 0"><span class="lbl">Stock faible</span><span class="val">{{ d.low_stock }}</span></div>
    <div class="kpi alerte" [class.on]="d.failed_payments > 0"><span class="lbl">Paiements échoués</span><span class="val">{{ d.failed_payments }}</span></div>
  </div>

  <div class="grille">
    <section class="carte chart-carte">
      <h2>Ventes des 30 derniers jours</h2>
      <svg class="chart" viewBox="0 0 100 40" preserveAspectRatio="none">
        @for (p of chart(); track p.date) {
          <rect [attr.x]="p.x - 1" [attr.y]="40 - (p.h * 0.38)" width="2" [attr.height]="p.h * 0.38" rx="0.5"></rect>
        }
      </svg>
    </section>

    <section class="carte">
      <h2>Top 5 produits</h2>
      @if (d.top_products.length === 0) {
        <p class="vide">Aucune vente pour l'instant.</p>
      } @else {
        <ol class="top">
          @for (p of d.top_products; track p.product_id) {
            <li><span>{{ p.name }}</span><strong>{{ p.quantity }}</strong></li>
          }
        </ol>
      }
    </section>
  </div>

  <section class="carte">
    <div class="carte-tete">
      <h2>Dernières commandes</h2>
      <a routerLink="/admin/commandes" class="lien">Toutes les commandes →</a>
    </div>
    @if (d.recent_orders.length === 0) {
      <p class="vide">Aucune commande.</p>
    } @else {
      <table>
        <thead><tr><th>Référence</th><th>Client</th><th>Total</th><th>Statut</th></tr></thead>
        <tbody>
          @for (o of d.recent_orders; track o.id) {
            <tr>
              <td>{{ o.reference }}</td>
              <td>{{ o.client }}</td>
              <td>{{ fcfa(o.total) }}</td>
              <td><span class="statut" [class]="statutClasse(o.status)">● {{ o.status_label }}</span></td>
            </tr>
          }
        </tbody>
      </table>
    }
  </section>
}
'@

Write-Fichier 'frontend/src/app/admin/tableau-de-bord/tableau-de-bord.scss' @'
.kpis {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
  gap: 14px;
  margin-bottom: 24px;
}

.kpi {
  padding: 18px;
  border: 1px solid var(--itt-border);
  border-radius: var(--itt-radius);
  display: flex;
  flex-direction: column;
  gap: 6px;

  .lbl {
    color: var(--itt-muted);
    font-size: 0.85rem;
  }

  .val {
    font-size: 1.4rem;
    font-weight: 800;
  }

  &.alerte.on {
    border-color: var(--itt-status-pending);

    .val {
      color: var(--itt-status-pending);
    }
  }
}

.grille {
  display: grid;
  grid-template-columns: 2fr 1fr;
  gap: 16px;
  margin-bottom: 16px;

  @media (max-width: 760px) {
    grid-template-columns: 1fr;
  }
}

.carte {
  border: 1px solid var(--itt-border);
  border-radius: var(--itt-radius);
  padding: 20px;
  margin-bottom: 16px;

  h2 {
    font-size: 1.05rem;
    margin: 0 0 16px;
  }
}

.carte-tete {
  display: flex;
  justify-content: space-between;
  align-items: baseline;

  .lien {
    color: var(--itt-green);
    font-weight: 600;
    font-size: 0.9rem;
  }
}

.chart {
  width: 100%;
  height: 160px;

  rect {
    fill: var(--itt-green);
    opacity: 0.85;
  }
}

.top {
  margin: 0;
  padding-left: 18px;

  li {
    display: flex;
    justify-content: space-between;
    padding: 8px 0;
    border-bottom: 1px solid var(--itt-border);

    strong {
      color: var(--itt-green);
    }
  }
}

.statut {
  font-weight: 600;
  font-size: 0.85rem;

  &.en_attente { color: var(--itt-status-pending); }
  &.payee { color: var(--itt-status-paid); }
  &.expediee { color: var(--itt-status-shipped); }
  &.livree { color: var(--itt-status-delivered); }
  &.annulee { color: var(--itt-status-cancelled); }
}

.vide {
  color: var(--itt-muted);
}
'@

Write-Fichier 'frontend/src/app/admin/tableau-de-bord/tableau-de-bord.ts' @'
import { Component, computed, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { AdminService } from '../../core/services/admin.service';
import { DashboardData } from '../../core/models/admin';
import { formatFcfa } from '../../shared/utils/format';

@Component({
  selector: 'app-tableau-de-bord',
  imports: [RouterLink],
  templateUrl: './tableau-de-bord.html',
  styleUrls: ['../admin.scss', './tableau-de-bord.scss'],
})
export class TableauDeBord implements OnInit {
  private readonly admin = inject(AdminService);
  protected readonly fcfa = formatFcfa;

  protected readonly data = signal<DashboardData | null>(null);
  protected readonly loading = signal(true);

  // Points du graphique (barres) calculés à partir des ventes sur 30 jours
  protected readonly chart = computed(() => {
    const chart = this.data()?.sales_chart ?? [];
    const max = Math.max(1, ...chart.map((d) => d.total));
    return chart.map((d, i) => ({
      x: chart.length > 1 ? (i / (chart.length - 1)) * 100 : 0,
      h: (d.total / max) * 100,
      date: d.date,
      total: d.total,
    }));
  });

  ngOnInit(): void {
    this.admin.dashboard().subscribe({
      next: (d) => {
        this.data.set(d);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  statutClasse(status: string): string {
    return status;
  }
}
'@

Write-Fichier 'frontend/src/app/core/models/admin.ts' @'
export interface DashboardData {
  today_sales: number;
  month_sales: number;
  pending_orders: number;
  out_of_stock: number;
  low_stock: number;
  failed_payments: number;
  sales_chart: { date: string; total: number }[];
  top_products: { product_id: number; name: string; quantity: number }[];
  recent_orders: AdminOrderRow[];
}

export interface AdminOrderRow {
  id: number;
  reference: string;
  client: string | null;
  total: number;
  status: string;
  status_label: string;
  created_at: string;
}

export interface Customer {
  id: number;
  full_name: string;
  email: string;
  phone: string | null;
  orders_count: number;
  is_blocked: boolean;
  email_verified: boolean;
  created_at: string;
}

export interface CustomerDetail {
  id: number;
  full_name: string;
  email: string;
  phone: string | null;
  is_blocked: boolean;
  total_spent: number;
  orders: AdminOrderRow[];
}

export interface PaymentRow {
  id: number;
  reference: string | null;
  client: string | null;
  method: string | null;
  amount: number;
  status: string;
  transaction_id: string | null;
  paid_at: string | null;
  created_at: string;
}
'@

Write-Fichier 'frontend/src/app/core/services/admin.service.ts' @'
import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { Paginated } from '../models/catalog';
import { Order } from '../models/shop';
import { AdminOrderRow, Customer, CustomerDetail, DashboardData, PaymentRow } from '../models/admin';

/** Espace administrateur : tableau de bord, commandes, clients, paiements. */
@Injectable({ providedIn: 'root' })
export class AdminService {
  private readonly http = inject(HttpClient);
  private readonly api = `${environment.apiUrl}/admin`;

  private params(obj: Record<string, string | number>): HttpParams {
    let p = new HttpParams();
    for (const [k, v] of Object.entries(obj)) {
      if (v !== undefined && v !== '') {
        p = p.set(k, String(v));
      }
    }
    return p;
  }

  dashboard(): Observable<DashboardData> {
    return this.http.get<ApiResponse<DashboardData>>(`${this.api}/dashboard`).pipe(map((r) => r.data));
  }

  orders(filters: Record<string, string | number> = {}): Observable<Paginated<AdminOrderRow>> {
    return this.http
      .get<ApiResponse<Paginated<AdminOrderRow>>>(`${this.api}/orders`, { params: this.params(filters) })
      .pipe(map((r) => r.data));
  }

  order(id: number): Observable<Order> {
    return this.http.get<ApiResponse<Order>>(`${this.api}/orders/${id}`).pipe(map((r) => r.data));
  }

  updateOrderStatus(id: number, status: string, reason?: string): Observable<Order> {
    return this.http
      .patch<ApiResponse<Order>>(`${this.api}/orders/${id}/status`, { status, reason })
      .pipe(map((r) => r.data));
  }

  customers(filters: Record<string, string | number> = {}): Observable<Paginated<Customer>> {
    return this.http
      .get<ApiResponse<Paginated<Customer>>>(`${this.api}/customers`, { params: this.params(filters) })
      .pipe(map((r) => r.data));
  }

  customer(id: number): Observable<CustomerDetail> {
    return this.http.get<ApiResponse<CustomerDetail>>(`${this.api}/customers/${id}`).pipe(map((r) => r.data));
  }

  toggleBlock(id: number): Observable<{ id: number; is_blocked: boolean }> {
    return this.http
      .patch<ApiResponse<{ id: number; is_blocked: boolean }>>(`${this.api}/customers/${id}/block`, {})
      .pipe(map((r) => r.data));
  }

  payments(filters: Record<string, string | number> = {}): Observable<Paginated<PaymentRow>> {
    return this.http
      .get<ApiResponse<Paginated<PaymentRow>>>(`${this.api}/payments`, { params: this.params(filters) })
      .pipe(map((r) => r.data));
  }
}
'@

# =====================================================================
Titre "Build et tests"
# =====================================================================
Set-Location (Join-Path $Root 'frontend')
$env:NG_CLI_ANALYTICS = 'false'
npx ng test --watch=false
$testsFront = ($LASTEXITCODE -eq 0)
npx ng build
$buildFront = ($LASTEXITCODE -eq 0)
Set-Location $Root

Titre "Commit"
git add -A
git commit -q -m "feat: ecrans admin (tableau de bord, commandes, clients, paiements) (J8)"
Info "Commit cree sur feature/admin-ui"

if ($testsFront -and $buildFront) {
    git checkout -q develop
    git merge -q --no-ff feature/admin-ui -m "Merge feature/admin-ui dans develop"
    Info "Fusionne dans develop (build + tests OK)."
} else {
    Alerte "Tests front : $testsFront | Build front : $buildFront"
    Alerte "La branche n'est PAS fusionnee. Envoyez les erreurs ci-dessus."
}

# Rechargement du front (apres la fusion : ne peut plus la bloquer)
docker info *> $null
if ($LASTEXITCODE -eq 0) { docker compose restart frontend }

Write-Host ""
Write-Host "  J8 complet. A tester (connecte en admin) :" -ForegroundColor Green
Write-Host "  Tableau de bord : http://localhost:4200/admin" -ForegroundColor Green
Write-Host "  Commandes       : http://localhost:4200/admin/commandes (changez un statut)" -ForegroundColor Green
Write-Host "  Clients         : http://localhost:4200/admin/clients (bloquez/debloquez)" -ForegroundColor Green
Write-Host "  Paiements       : http://localhost:4200/admin/paiements" -ForegroundColor Green
