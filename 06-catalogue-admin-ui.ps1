# =====================================================================
#  IT Tools - J3 (suite) - Script 06 : ecrans admin du catalogue (Angular)
#  - Services Angular (catalogue public + admin)
#  - Mise en page admin (barre horizontale), tableau de bord
#  - Liste des produits (recherche, filtres, pagination, actions)
#  - Formulaire produit en deux colonnes + upload de photos
#  - Gestion des categories
#  Prerequis : script 05 (back-end catalogue) deja passe.
#  Lancement :
#    powershell -ExecutionPolicy Bypass -File .\06-catalogue-admin-ui.ps1
#    (option) -Root "C:\Users\elvis\Desktop\it-tools"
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

# --- 0. Verifications ------------------------------------------------
Titre "Verifications"
if (-not (Test-Path (Join-Path $Root 'frontend\angular.json'))) { throw "Projet Angular introuvable dans $Root (-Root)." }
Set-Location $Root
Info "Projet : $Root"

# --- 1. Branche Git --------------------------------------------------
Titre "Branche feature/catalogue-admin-ui"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -q -m "chore: modifications locales avant J3 (UI admin)" }
git checkout -q develop; Check "git checkout develop"
git show-ref --verify --quiet refs/heads/feature/catalogue-admin-ui
if ($LASTEXITCODE -eq 0) { git checkout -q feature/catalogue-admin-ui } else { git checkout -q -b feature/catalogue-admin-ui }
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
      <a routerLink="/admin/produits" routerLinkActive="active">Produits</a>
      <a routerLink="/admin/categories" routerLinkActive="active">Catégories</a>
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
        path: 'categories',
        loadComponent: () => import('./categories/categories').then((m) => m.Categories),
        title: 'Catégories | Admin IT Tools',
      },
    ],
  },
];
'@

Write-Fichier 'frontend/src/app/admin/admin.scss' @'
/* Styles partages des pages admin (mise en page a plat, sans cartes) */
.page-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 16px;
  margin-bottom: 24px;

  h1 {
    font-size: 1.7rem;
    font-weight: 800;
    margin: 0;
  }
}

.toolbar {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin-bottom: 20px;

  input[type='search'],
  input[type='text'],
  select {
    padding: 10px 14px;
    border: 1.5px solid var(--itt-border);
    border-radius: var(--itt-radius-sm);
    font: inherit;

    &:focus {
      outline: none;
      border-color: var(--itt-green);
    }
  }

  input[type='search'] {
    flex: 1;
    min-width: 220px;
  }
}

table {
  width: 100%;
  border-collapse: collapse;
  font-size: 0.92rem;

  th,
  td {
    text-align: left;
    padding: 12px 14px;
    border-bottom: 1px solid var(--itt-border);
    vertical-align: middle;
  }

  thead th {
    background: var(--itt-grey-bg);
    font-weight: 700;
    color: var(--itt-muted);
    white-space: nowrap;
  }

  tbody tr:hover {
    background: var(--itt-green-soft);
  }
}

.thumb {
  width: 44px;
  height: 44px;
  border-radius: 8px;
  object-fit: contain;
  background: var(--itt-grey-bg);
}

.badge {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-weight: 600;
  font-size: 0.85rem;

  &::before {
    content: '';
    width: 8px;
    height: 8px;
    border-radius: 50%;
    background: currentColor;
  }

  &.ok {
    color: var(--itt-status-paid);
  }

  &.low {
    color: var(--itt-status-pending);
  }

  &.out {
    color: var(--itt-status-cancelled);
  }
}

.tag {
  display: inline-block;
  padding: 2px 10px;
  border-radius: var(--itt-radius-pill);
  font-size: 0.78rem;
  font-weight: 600;
  background: var(--itt-grey-bg);
  color: var(--itt-muted);

  &.on {
    background: var(--itt-green-soft);
    color: var(--itt-green-dark);
  }
}

.row-actions {
  display: flex;
  gap: 8px;
  white-space: nowrap;

  button,
  a {
    background: none;
    border: none;
    color: var(--itt-green);
    font-weight: 600;
    font-size: 0.88rem;
    padding: 4px;

    &.danger {
      color: var(--itt-status-cancelled);
    }
  }
}

.pagination {
  display: flex;
  align-items: center;
  gap: 14px;
  margin-top: 20px;
  justify-content: center;

  button {
    padding: 8px 16px;
    border: 1.5px solid var(--itt-border);
    border-radius: var(--itt-radius-pill);
    background: #fff;
    font-weight: 600;

    &:disabled {
      opacity: 0.4;
      cursor: not-allowed;
    }
  }
}

.empty {
  padding: 48px;
  text-align: center;
  color: var(--itt-muted);
}

.alert {
  padding: 12px 16px;
  border-radius: var(--itt-radius-sm);
  margin-bottom: 16px;
  font-weight: 500;

  &.error {
    background: #fdecec;
    color: #a12f2f;
  }

  &.success {
    background: var(--itt-green-soft);
    color: var(--itt-green-dark);
  }
}

.btn-sm {
  padding: 8px 18px;
  font-size: 0.9rem;
}
'@

Write-Fichier 'frontend/src/app/admin/categories/categories.html' @'
<div class="page-head">
  <h1>Catégories</h1>
</div>

@if (error()) {
  <p class="alert error">{{ error() }}</p>
}

<div class="toolbar">
  <input type="text" placeholder="Nom de la nouvelle catégorie" [(ngModel)]="newName" (keyup.enter)="add()" />
  <button type="button" class="btn btn-primary btn-sm" (click)="add()">Ajouter</button>
</div>

<table>
  <thead>
    <tr>
      <th>Nom</th>
      <th>Produits</th>
      <th>Statut</th>
      <th></th>
    </tr>
  </thead>
  <tbody>
    @for (c of categories(); track c.id) {
      <tr>
        <td>
          @if (editingId() === c.id) {
            <input type="text" [(ngModel)]="editName" (keyup.enter)="saveEdit(c)" />
          } @else {
            {{ c.name }}
          }
        </td>
        <td>{{ c.products_count ?? 0 }}</td>
        <td><span class="tag" [class.on]="c.is_active">{{ c.is_active ? 'Active' : 'Inactive' }}</span></td>
        <td>
          <div class="row-actions">
            @if (editingId() === c.id) {
              <button type="button" (click)="saveEdit(c)">Enregistrer</button>
              <button type="button" (click)="editingId.set(null)">Annuler</button>
            } @else {
              <button type="button" (click)="startEdit(c)">Renommer</button>
              <button type="button" (click)="toggle(c)">{{ c.is_active ? 'Désactiver' : 'Activer' }}</button>
              <button type="button" class="danger" (click)="remove(c)">Supprimer</button>
            }
          </div>
        </td>
      </tr>
    }
  </tbody>
</table>
'@

Write-Fichier 'frontend/src/app/admin/categories/categories.scss' @'
td input[type='text'] {
  padding: 6px 10px;
  border: 1.5px solid var(--itt-green);
  border-radius: var(--itt-radius-sm);
  font: inherit;
}
'@

Write-Fichier 'frontend/src/app/admin/categories/categories.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { AdminCatalogService } from '../../core/services/admin-catalog.service';
import { Category } from '../../core/models/catalog';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-admin-categories',
  imports: [FormsModule],
  templateUrl: './categories.html',
  styleUrls: ['../admin.scss', './categories.scss'],
})
export class Categories implements OnInit {
  private readonly service = inject(AdminCatalogService);

  protected readonly categories = signal<Category[]>([]);
  protected readonly error = signal('');
  protected readonly editingId = signal<number | null>(null);

  protected newName = '';
  protected editName = '';

  ngOnInit(): void {
    this.load();
  }

  add(): void {
    const name = this.newName.trim();
    if (!name) {
      return;
    }
    this.service.createCategory({ name }).subscribe({
      next: () => {
        this.newName = '';
        this.load();
      },
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  startEdit(category: Category): void {
    this.editingId.set(category.id);
    this.editName = category.name;
  }

  saveEdit(category: Category): void {
    const name = this.editName.trim();
    if (!name) {
      return;
    }
    this.service.updateCategory(category.id, { name }).subscribe({
      next: () => {
        this.editingId.set(null);
        this.load();
      },
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  toggle(category: Category): void {
    this.service.updateCategory(category.id, { is_active: !category.is_active }).subscribe({
      next: () => this.load(),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  remove(category: Category): void {
    if (!confirm(`Supprimer la catégorie « ${category.name} » ?`)) {
      return;
    }
    this.service.deleteCategory(category.id).subscribe({
      next: () => this.load(),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  private load(): void {
    this.error.set('');
    this.service.categories().subscribe({
      next: (c) => this.categories.set(c),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }
}
'@

Write-Fichier 'frontend/src/app/admin/produit-form/produit-form.html' @'
<div class="page-head">
  <h1>{{ isEdit ? 'Modifier le produit' : 'Nouveau produit' }}</h1>
  <a routerLink="/admin/produits" class="btn btn-outline btn-sm">Retour à la liste</a>
</div>

@if (error()) {
  <p class="alert error">{{ error() }}</p>
}
@if (success()) {
  <p class="alert success">{{ success() }}</p>
}

<form [formGroup]="form" (ngSubmit)="submit()" novalidate class="grille">
  <!-- Colonne gauche : informations -->
  <section class="col">
    <h2>Informations</h2>

    <label>
      Nom
      <input type="text" formControlName="name" />
      @if (fieldErrors()['name']) { <span class="err">{{ fieldErrors()['name'] }}</span> }
    </label>

    <div class="deux">
      <label>
        Référence (SKU)
        <input type="text" formControlName="sku" />
        @if (fieldErrors()['sku']) { <span class="err">{{ fieldErrors()['sku'] }}</span> }
      </label>
      <label>
        Catégorie
        <select formControlName="category_id">
          <option [ngValue]="null" disabled>Choisir…</option>
          @for (c of categories(); track c.id) { <option [ngValue]="c.id">{{ c.name }}</option> }
        </select>
      </label>
    </div>

    <label>
      Marque
      <select formControlName="brand_id">
        <option [ngValue]="null" disabled>Choisir…</option>
        @for (b of brands(); track b.id) { <option [ngValue]="b.id">{{ b.name }}</option> }
      </select>
    </label>

    <div class="deux">
      <label>
        Prix (FCFA)
        <input type="number" formControlName="price" min="0" />
        @if (fieldErrors()['price']) { <span class="err">{{ fieldErrors()['price'] }}</span> }
      </label>
      <label>
        Prix barré (facultatif)
        <input type="number" formControlName="compare_at_price" min="0" />
        @if (fieldErrors()['compare_at_price']) { <span class="err">{{ fieldErrors()['compare_at_price'] }}</span> }
      </label>
    </div>

    <label>
      Description courte
      <input type="text" formControlName="short_description" maxlength="300" />
    </label>

    <label>
      Description
      <textarea formControlName="description" rows="5"></textarea>
    </label>

    <div class="specs">
      <div class="specs-head">
        <span>Caractéristiques techniques</span>
        <button type="button" class="link" (click)="addSpec()">+ Ajouter</button>
      </div>
      <div formArrayName="specs">
        @for (spec of specs.controls; track $index) {
          <div class="spec-row" [formGroupName]="$index">
            <input type="text" formControlName="key" placeholder="Ex : Processeur" />
            <input type="text" formControlName="value" placeholder="Ex : Core i5" />
            <button type="button" class="danger" (click)="removeSpec($index)">✕</button>
          </div>
        }
      </div>
    </div>
  </section>

  <!-- Colonne droite : stock, options, photos -->
  <section class="col">
    <h2>Stock et options</h2>
    <div class="deux">
      <label>
        Quantité en stock
        <input type="number" formControlName="stock" min="0" />
      </label>
      <label>
        Seuil d'alerte
        <input type="number" formControlName="low_stock_threshold" min="0" />
      </label>
    </div>

    <label class="check">
      <input type="checkbox" formControlName="is_featured" /> Mettre en avant (meilleures ventes)
    </label>
    <label class="check">
      <input type="checkbox" formControlName="is_active" /> Produit actif (visible sur le site)
    </label>

    <h2>Photos</h2>
    @if (!isEdit) {
      <p class="hint">Enregistrez le produit pour pouvoir ajouter des photos.</p>
    } @else {
      <div
        class="dropzone"
        (dragover)="$event.preventDefault()"
        (drop)="onDrop($event)"
        (click)="fileInput.click()"
      >
        <input #fileInput type="file" accept="image/jpeg,image/png,image/webp" multiple hidden (change)="onFileSelected($event)" />
        <p>{{ uploading() ? 'Envoi en cours…' : 'Glissez des photos ici ou cliquez' }}</p>
        <small>JPG, PNG ou WebP · 800 × 800 px minimum · 5 Mo max</small>
      </div>

      @if (images().length) {
        <div class="gallery">
          @for (img of images(); track img.id) {
            <figure>
              <img [src]="img.url_small" [alt]="img.alt || ''" />
              <button type="button" class="danger" (click)="deleteImage(img)">Supprimer</button>
            </figure>
          }
        </div>
      }
    }
  </section>

  <div class="actions">
    <button type="submit" class="btn btn-primary" [disabled]="saving()">
      {{ saving() ? 'Enregistrement…' : isEdit ? 'Enregistrer les modifications' : 'Créer le produit' }}
    </button>
  </div>
</form>
'@

Write-Fichier 'frontend/src/app/admin/produit-form/produit-form.scss' @'
.grille {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 32px;

  @media (max-width: 860px) {
    grid-template-columns: 1fr;
  }
}

.col h2 {
  font-size: 1.1rem;
  font-weight: 700;
  margin: 0 0 16px;
  padding-bottom: 8px;
  border-bottom: 1px solid var(--itt-border);
}

.col h2:not(:first-child) {
  margin-top: 28px;
}

label {
  display: grid;
  gap: 6px;
  margin-bottom: 16px;
  font-weight: 600;
  font-size: 0.9rem;

  input,
  select,
  textarea {
    padding: 10px 14px;
    border: 1.5px solid var(--itt-border);
    border-radius: var(--itt-radius-sm);
    font: inherit;

    &:focus {
      outline: none;
      border-color: var(--itt-green);
    }
  }
}

.deux {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 14px;
}

.check {
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 500;
}

.err {
  color: var(--itt-status-cancelled);
  font-size: 0.82rem;
  font-weight: 500;
}

.link {
  background: none;
  border: none;
  color: var(--itt-green);
  font-weight: 600;
}

.specs-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-weight: 600;
  font-size: 0.9rem;
  margin-bottom: 10px;
}

.spec-row {
  display: grid;
  grid-template-columns: 1fr 1fr auto;
  gap: 8px;
  margin-bottom: 8px;

  input {
    padding: 8px 12px;
    border: 1.5px solid var(--itt-border);
    border-radius: var(--itt-radius-sm);
    font: inherit;
  }

  .danger {
    background: none;
    border: none;
    color: var(--itt-status-cancelled);
    font-weight: 700;
  }
}

.dropzone {
  border: 2px dashed var(--itt-border);
  border-radius: var(--itt-radius);
  padding: 28px;
  text-align: center;
  cursor: pointer;
  color: var(--itt-muted);

  &:hover {
    border-color: var(--itt-green);
    background: var(--itt-green-soft);
  }

  p {
    margin: 0 0 4px;
    font-weight: 600;
  }
}

.hint {
  color: var(--itt-muted);
  font-size: 0.9rem;
}

.gallery {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(100px, 1fr));
  gap: 12px;
  margin-top: 16px;

  figure {
    margin: 0;
    text-align: center;

    img {
      width: 100%;
      aspect-ratio: 1;
      object-fit: contain;
      background: var(--itt-grey-bg);
      border-radius: var(--itt-radius-sm);
    }

    .danger {
      background: none;
      border: none;
      color: var(--itt-status-cancelled);
      font-size: 0.8rem;
      font-weight: 600;
      margin-top: 4px;
    }
  }
}

.actions {
  grid-column: 1 / -1;
  padding-top: 16px;
  border-top: 1px solid var(--itt-border);
}
'@

Write-Fichier 'frontend/src/app/admin/produit-form/produit-form.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormArray, FormGroup, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { forkJoin } from 'rxjs';
import { AdminCatalogService } from '../../core/services/admin-catalog.service';
import { Brand, Category, Product, ProductFormData, ProductImage } from '../../core/models/catalog';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-produit-form',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './produit-form.html',
  styleUrls: ['../admin.scss', './produit-form.scss'],
})
export class ProduitForm implements OnInit {
  private readonly fb = inject(NonNullableFormBuilder);
  private readonly service = inject(AdminCatalogService);
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);

  protected readonly categories = signal<Category[]>([]);
  protected readonly brands = signal<Brand[]>([]);
  protected readonly images = signal<ProductImage[]>([]);
  protected readonly productId = signal<number | null>(null);
  protected readonly saving = signal(false);
  protected readonly uploading = signal(false);
  protected readonly error = signal('');
  protected readonly success = signal('');
  protected readonly fieldErrors = signal<Record<string, string>>({});

  protected readonly form = this.fb.group({
    name: ['', [Validators.required, Validators.maxLength(200)]],
    sku: ['', [Validators.required, Validators.maxLength(60)]],
    category_id: [null as number | null, Validators.required],
    brand_id: [null as number | null, Validators.required],
    short_description: [''],
    description: [''],
    price: [0, [Validators.required, Validators.min(0)]],
    compare_at_price: [null as number | null],
    stock: [0, [Validators.required, Validators.min(0)]],
    low_stock_threshold: [5, [Validators.min(0)]],
    is_featured: [false],
    is_active: [true],
    specs: this.fb.array<FormGroup>([]),
  });

  get specs(): FormArray<FormGroup> {
    return this.form.get('specs') as FormArray<FormGroup>;
  }

  get isEdit(): boolean {
    return this.productId() !== null;
  }

  ngOnInit(): void {
    forkJoin({ categories: this.service.categories(), brands: this.service.brands() }).subscribe({
      next: ({ categories, brands }) => {
        this.categories.set(categories);
        this.brands.set(brands);
      },
      error: (err) => this.error.set(extractApiError(err).message),
    });

    const id = this.route.snapshot.paramMap.get('id');
    if (id && id !== 'nouveau') {
      this.productId.set(Number(id));
      this.service.product(Number(id)).subscribe({
        next: (p) => this.fill(p),
        error: (err) => this.error.set(extractApiError(err).message),
      });
    } else {
      this.addSpec();
    }
  }

  addSpec(key = '', value = ''): void {
    this.specs.push(this.fb.group({ key: [key], value: [value] }));
  }

  removeSpec(index: number): void {
    this.specs.removeAt(index);
  }

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.saving.set(true);
    this.error.set('');
    this.success.set('');
    this.fieldErrors.set({});

    const data = this.toPayload();
    const request = this.isEdit
      ? this.service.updateProduct(this.productId()!, data)
      : this.service.createProduct(data);

    request.subscribe({
      next: (product) => {
        this.saving.set(false);
        if (!this.isEdit) {
          this.productId.set(product.id);
          this.images.set(product.images);
          this.success.set('Produit créé. Vous pouvez maintenant ajouter des photos.');
          void this.router.navigate(['/admin/produits', product.id], { replaceUrl: true });
        } else {
          this.success.set('Modifications enregistrées.');
        }
      },
      error: (err) => {
        this.saving.set(false);
        const { message, fields } = extractApiError(err);
        this.error.set(message);
        this.fieldErrors.set(fields);
      },
    });
  }

  /* ---- Photos ---- */
  onFileSelected(event: Event): void {
    const input = event.target as HTMLInputElement;
    if (input.files?.length) {
      this.upload(Array.from(input.files));
      input.value = '';
    }
  }

  onDrop(event: DragEvent): void {
    event.preventDefault();
    if (event.dataTransfer?.files.length) {
      this.upload(Array.from(event.dataTransfer.files));
    }
  }

  deleteImage(image: ProductImage): void {
    if (!this.productId() || !confirm('Supprimer cette photo ?')) {
      return;
    }
    this.service.deleteImage(this.productId()!, image.id).subscribe({
      next: () => this.images.update((list) => list.filter((i) => i.id !== image.id)),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  private upload(files: File[]): void {
    const id = this.productId();
    if (!id) {
      this.error.set("Enregistrez d'abord le produit avant d'ajouter des photos.");
      return;
    }
    this.uploading.set(true);
    this.error.set('');
    let remaining = files.length;
    for (const file of files) {
      this.service.uploadImage(id, file).subscribe({
        next: (image) => {
          this.images.update((list) => [...list, image]);
          if (--remaining === 0) {
            this.uploading.set(false);
          }
        },
        error: (err) => {
          this.error.set(extractApiError(err).message);
          this.uploading.set(false);
        },
      });
    }
  }

  private fill(p: Product): void {
    this.images.set(p.images);
    this.specs.clear();
    for (const [key, value] of Object.entries(p.specs ?? {})) {
      this.addSpec(key, value);
    }
    if (this.specs.length === 0) {
      this.addSpec();
    }
    this.form.patchValue({
      name: p.name,
      sku: p.sku,
      category_id: p.category?.id ?? null,
      brand_id: p.brand?.id ?? null,
      short_description: p.short_description ?? '',
      description: p.description ?? '',
      price: p.price,
      compare_at_price: p.compare_at_price,
      stock: p.stock,
      low_stock_threshold: p.low_stock ? p.stock : 5,
      is_featured: p.is_featured,
      is_active: p.is_active,
    });
  }

  private toPayload(): ProductFormData {
    const raw = this.form.getRawValue();
    const specs: Record<string, string> = {};
    for (const group of raw.specs) {
      const key = String(group['key'] ?? '').trim();
      const value = String(group['value'] ?? '').trim();
      if (key && value) {
        specs[key] = value;
      }
    }
    return {
      name: raw.name,
      sku: raw.sku,
      category_id: raw.category_id,
      brand_id: raw.brand_id,
      short_description: raw.short_description || null,
      description: raw.description || null,
      price: Number(raw.price),
      compare_at_price: raw.compare_at_price ? Number(raw.compare_at_price) : null,
      stock: Number(raw.stock),
      low_stock_threshold: Number(raw.low_stock_threshold),
      specs,
      is_featured: raw.is_featured,
      is_active: raw.is_active,
    };
  }
}
'@

Write-Fichier 'frontend/src/app/admin/produits/produits.html' @'
<div class="page-head">
  <h1>Produits</h1>
  <a routerLink="/admin/produits/nouveau" class="btn btn-primary btn-sm">+ Nouveau produit</a>
</div>

@if (error()) {
  <p class="alert error">{{ error() }}</p>
}

<div class="toolbar">
  <input type="search" placeholder="Rechercher (nom, SKU)…" [(ngModel)]="search" (ngModelChange)="onSearch()" />
  <select [(ngModel)]="categoryFilter" (ngModelChange)="onFilterChange()">
    <option value="">Toutes les catégories</option>
    @for (c of categories(); track c.id) {
      <option [value]="c.slug">{{ c.name }}</option>
    }
  </select>
  <select [(ngModel)]="stockFilter" (ngModelChange)="onFilterChange()">
    <option value="">Tout le stock</option>
    <option value="low">Stock faible</option>
    <option value="out">En rupture</option>
  </select>
  <select [(ngModel)]="activeFilter" (ngModelChange)="onFilterChange()">
    <option value="">Tous les statuts</option>
    <option value="1">Actifs</option>
    <option value="0">Inactifs</option>
  </select>
</div>

@if (page(); as p) {
  @if (p.items.length === 0) {
    <p class="empty">Aucun produit ne correspond.</p>
  } @else {
    <table>
      <thead>
        <tr>
          <th></th>
          <th>Nom</th>
          <th>Catégorie</th>
          <th>Prix</th>
          <th>Stock</th>
          <th>Statut</th>
          <th></th>
        </tr>
      </thead>
      <tbody>
        @for (item of p.items; track item.id) {
          <tr>
            <td>
              @if (item.image) {
                <img class="thumb" [src]="item.image.url_small" [alt]="item.image.alt || item.name" />
              } @else {
                <div class="thumb"></div>
              }
            </td>
            <td>{{ item.name }}<br /><small>{{ item.brand }}</small></td>
            <td>{{ item.category?.name }}</td>
            <td>{{ fcfa(item.price) }}</td>
            <td>
              <span class="badge" [class]="stockLabel(item).cls">{{ stockLabel(item).text }}</span>
            </td>
            <td><span class="tag" [class.on]="item.is_featured">{{ item.is_featured ? 'En avant' : 'Standard' }}</span></td>
            <td>
              <div class="row-actions">
                <a [routerLink]="['/admin/produits', item.id]">Modifier</a>
                <button type="button" class="danger" (click)="remove(item)">Supprimer</button>
              </div>
            </td>
          </tr>
        }
      </tbody>
    </table>

    <div class="pagination">
      <button type="button" [disabled]="p.pagination.current_page <= 1" (click)="goTo(p.pagination.current_page - 1)">
        Précédent
      </button>
      <span>Page {{ p.pagination.current_page }} / {{ p.pagination.last_page }} · {{ p.pagination.total }} produits</span>
      <button
        type="button"
        [disabled]="p.pagination.current_page >= p.pagination.last_page"
        (click)="goTo(p.pagination.current_page + 1)"
      >
        Suivant
      </button>
    </div>
  }
} @else if (loading()) {
  <p class="empty">Chargement…</p>
}
'@

Write-Fichier 'frontend/src/app/admin/produits/produits.scss' @'
small {
  color: var(--itt-muted);
}
'@

Write-Fichier 'frontend/src/app/admin/produits/produits.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { Subject } from 'rxjs';
import { debounceTime, distinctUntilChanged } from 'rxjs/operators';
import { AdminCatalogService } from '../../core/services/admin-catalog.service';
import { Category, Paginated, ProductListItem } from '../../core/models/catalog';
import { formatFcfa } from '../../shared/utils/format';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-admin-produits',
  imports: [FormsModule, RouterLink],
  templateUrl: './produits.html',
  styleUrls: ['../admin.scss', './produits.scss'],
})
export class Produits implements OnInit {
  private readonly service = inject(AdminCatalogService);
  protected readonly fcfa = formatFcfa;

  protected readonly page = signal<Paginated<ProductListItem> | null>(null);
  protected readonly categories = signal<Category[]>([]);
  protected readonly loading = signal(false);
  protected readonly error = signal('');

  protected search = '';
  protected categoryFilter = '';
  protected stockFilter = '';
  protected activeFilter = '';
  private currentPage = 1;

  private readonly search$ = new Subject<void>();

  ngOnInit(): void {
    this.service.categories().subscribe({ next: (c) => this.categories.set(c) });
    this.search$.pipe(debounceTime(300), distinctUntilChanged()).subscribe(() => {
      this.currentPage = 1;
      this.load();
    });
    this.load();
  }

  onSearch(): void {
    this.search$.next();
  }

  onFilterChange(): void {
    this.currentPage = 1;
    this.load();
  }

  goTo(page: number): void {
    this.currentPage = page;
    this.load();
  }

  stockLabel(item: ProductListItem): { cls: string; text: string } {
    if (!item.in_stock) {
      return { cls: 'out', text: 'Rupture' };
    }
    return { cls: 'ok', text: 'En stock' };
  }

  remove(item: ProductListItem): void {
    if (!confirm(`Supprimer « ${item.name} » ? Il restera lié aux anciennes commandes.`)) {
      return;
    }
    this.service.deleteProduct(item.id).subscribe({
      next: () => this.load(),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  private load(): void {
    this.loading.set(true);
    this.error.set('');
    this.service
      .products({
        q: this.search,
        category: this.categoryFilter,
        stock_state: this.stockFilter,
        active: this.activeFilter,
        page: this.currentPage,
      })
      .subscribe({
        next: (page) => {
          this.page.set(page);
          this.loading.set(false);
        },
        error: (err) => {
          this.error.set(extractApiError(err).message);
          this.loading.set(false);
        },
      });
  }
}
'@

Write-Fichier 'frontend/src/app/admin/tableau-de-bord/tableau-de-bord.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { RouterLink } from '@angular/router';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../../core/models/api';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

/** Tableau de bord provisoire (complet au J8). */
@Component({
  selector: 'app-tableau-de-bord',
  imports: [RouterLink],
  template: `
    <h1>Tableau de bord</h1>
    <p>Bonjour <strong>{{ auth.user()?.first_name }}</strong>, bienvenue dans l'administration d'IT Tools.</p>
    <p class="check" [class.ok]="serverCheck() === 'ok'">
      Accès serveur : {{ serverCheck() === 'ok' ? 'confirmé par Laravel' : serverCheck() }}
    </p>
    <div class="raccourcis">
      <a routerLink="/admin/produits" class="btn btn-primary btn-sm">Gérer les produits</a>
      <a routerLink="/admin/categories" class="btn btn-outline btn-sm">Gérer les catégories</a>
    </div>
    <p class="muted">Statistiques, commandes et clients arrivent au J8.</p>
  `,
  styles: `
    h1 { font-size: 1.7rem; font-weight: 800; margin: 0 0 16px; }
    .check { padding: 12px 0; border-top: 1px solid var(--itt-border); border-bottom: 1px solid var(--itt-border); }
    .check.ok { color: var(--itt-green); font-weight: 600; }
    .raccourcis { display: flex; gap: 12px; margin: 24px 0; flex-wrap: wrap; }
    .btn-sm { padding: 8px 18px; font-size: 0.9rem; }
    .muted { color: var(--itt-muted); }
  `,
})
export class TableauDeBord implements OnInit {
  private readonly http = inject(HttpClient);
  protected readonly auth = inject(AuthService);
  protected readonly serverCheck = signal('vérification…');

  ngOnInit(): void {
    this.http.get<ApiResponse<unknown>>(`${environment.apiUrl}/admin/ping`).subscribe({
      next: () => this.serverCheck.set('ok'),
      error: (err) => this.serverCheck.set(extractApiError(err).message),
    });
  }
}
'@

Write-Fichier 'frontend/src/app/core/models/catalog.ts' @'
export interface Paginated<T> {
  items: T[];
  pagination: {
    current_page: number;
    last_page: number;
    per_page: number;
    total: number;
  };
}

export interface Category {
  id: number;
  name: string;
  slug: string;
  description: string | null;
  image_url: string | null;
  position: number;
  is_active: boolean;
  products_count?: number;
}

export interface Brand {
  id: number;
  name: string;
  slug: string;
  logo_url: string | null;
  products_count?: number;
}

export interface ProductImage {
  id: number;
  url_small: string;
  url_medium: string;
  url_large: string;
  alt: string | null;
  position: number;
}

export interface ProductListItem {
  id: number;
  name: string;
  slug: string;
  price: number;
  compare_at_price: number | null;
  discount_percent: number | null;
  in_stock: boolean;
  is_featured: boolean;
  brand?: string;
  category?: { name: string; slug: string };
  image?: { url_small: string; alt: string | null } | null;
}

export interface Product {
  id: number;
  name: string;
  slug: string;
  sku: string;
  short_description: string | null;
  description: string | null;
  price: number;
  compare_at_price: number | null;
  discount_percent: number | null;
  stock: number;
  in_stock: boolean;
  low_stock: boolean;
  is_featured: boolean;
  is_active: boolean;
  specs: Record<string, string>;
  category?: Category;
  brand?: Brand;
  images: ProductImage[];
  created_at: string;
}

export interface ProductFormData {
  category_id: number | null;
  brand_id: number | null;
  name: string;
  sku: string;
  short_description: string | null;
  description: string | null;
  price: number;
  compare_at_price: number | null;
  stock: number;
  low_stock_threshold: number;
  specs: Record<string, string>;
  is_featured: boolean;
  is_active: boolean;
}
'@

Write-Fichier 'frontend/src/app/core/services/admin-catalog.service.ts' @'
import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import {
  Brand,
  Category,
  Paginated,
  Product,
  ProductFormData,
  ProductImage,
  ProductListItem,
} from '../models/catalog';

/** Gestion du catalogue côté administrateur (CRUD). */
@Injectable({ providedIn: 'root' })
export class AdminCatalogService {
  private readonly http = inject(HttpClient);
  private readonly api = `${environment.apiUrl}/admin`;

  /* ---- Produits ---- */
  products(params: Record<string, string | number> = {}): Observable<Paginated<ProductListItem>> {
    let httpParams = new HttpParams();
    for (const [k, v] of Object.entries(params)) {
      if (v !== undefined && v !== '') {
        httpParams = httpParams.set(k, String(v));
      }
    }
    return this.http
      .get<ApiResponse<Paginated<ProductListItem>>>(`${this.api}/products`, { params: httpParams })
      .pipe(map((r) => r.data));
  }

  product(id: number): Observable<Product> {
    return this.http.get<ApiResponse<Product>>(`${this.api}/products/${id}`).pipe(map((r) => r.data));
  }

  createProduct(data: ProductFormData): Observable<Product> {
    return this.http.post<ApiResponse<Product>>(`${this.api}/products`, data).pipe(map((r) => r.data));
  }

  updateProduct(id: number, data: Partial<ProductFormData>): Observable<Product> {
    return this.http.put<ApiResponse<Product>>(`${this.api}/products/${id}`, data).pipe(map((r) => r.data));
  }

  updateStock(id: number, stock: number, threshold: number): Observable<Product> {
    return this.http
      .patch<ApiResponse<Product>>(`${this.api}/products/${id}/stock`, { stock, low_stock_threshold: threshold })
      .pipe(map((r) => r.data));
  }

  deleteProduct(id: number): Observable<void> {
    return this.http.delete<ApiResponse<null>>(`${this.api}/products/${id}`).pipe(map(() => undefined));
  }

  restoreProduct(id: number): Observable<Product> {
    return this.http.post<ApiResponse<Product>>(`${this.api}/products/${id}/restore`, {}).pipe(map((r) => r.data));
  }

  /* ---- Photos ---- */
  uploadImage(productId: number, file: File, alt?: string): Observable<ProductImage> {
    const form = new FormData();
    form.append('image', file);
    if (alt) {
      form.append('alt', alt);
    }
    return this.http
      .post<ApiResponse<ProductImage>>(`${this.api}/products/${productId}/images`, form)
      .pipe(map((r) => r.data));
  }

  deleteImage(productId: number, imageId: number): Observable<void> {
    return this.http
      .delete<ApiResponse<null>>(`${this.api}/products/${productId}/images/${imageId}`)
      .pipe(map(() => undefined));
  }

  reorderImages(productId: number, order: number[]): Observable<ProductImage[]> {
    return this.http
      .put<ApiResponse<ProductImage[]>>(`${this.api}/products/${productId}/images/reorder`, { order })
      .pipe(map((r) => r.data));
  }

  /* ---- Catégories ---- */
  categories(): Observable<Category[]> {
    return this.http.get<ApiResponse<Category[]>>(`${this.api}/categories`).pipe(map((r) => r.data));
  }

  createCategory(data: Partial<Category>): Observable<Category> {
    return this.http.post<ApiResponse<Category>>(`${this.api}/categories`, data).pipe(map((r) => r.data));
  }

  updateCategory(id: number, data: Partial<Category>): Observable<Category> {
    return this.http.put<ApiResponse<Category>>(`${this.api}/categories/${id}`, data).pipe(map((r) => r.data));
  }

  deleteCategory(id: number): Observable<void> {
    return this.http.delete<ApiResponse<null>>(`${this.api}/categories/${id}`).pipe(map(() => undefined));
  }

  /* ---- Marques ---- */
  brands(): Observable<Brand[]> {
    return this.http.get<ApiResponse<Brand[]>>(`${this.api}/brands`).pipe(map((r) => r.data));
  }

  createBrand(data: Partial<Brand>): Observable<Brand> {
    return this.http.post<ApiResponse<Brand>>(`${this.api}/brands`, data).pipe(map((r) => r.data));
  }
}
'@

Write-Fichier 'frontend/src/app/core/services/catalog.service.ts' @'
import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { Brand, Category, Paginated, Product, ProductListItem } from '../models/catalog';

/** Catalogue public (lecture seule). */
@Injectable({ providedIn: 'root' })
export class CatalogService {
  private readonly http = inject(HttpClient);
  private readonly api = environment.apiUrl;

  categories(): Observable<Category[]> {
    return this.http.get<ApiResponse<Category[]>>(`${this.api}/categories`).pipe(map((r) => r.data));
  }

  brands(): Observable<Brand[]> {
    return this.http.get<ApiResponse<Brand[]>>(`${this.api}/brands`).pipe(map((r) => r.data));
  }

  products(filters: Record<string, string | number | boolean | undefined> = {}): Observable<Paginated<ProductListItem>> {
    let params = new HttpParams();
    for (const [key, value] of Object.entries(filters)) {
      if (value !== undefined && value !== '' && value !== false) {
        params = params.set(key, String(value));
      }
    }
    return this.http
      .get<ApiResponse<Paginated<ProductListItem>>>(`${this.api}/products`, { params })
      .pipe(map((r) => r.data));
  }

  product(slug: string): Observable<Product> {
    return this.http.get<ApiResponse<Product>>(`${this.api}/products/${slug}`).pipe(map((r) => r.data));
  }
}
'@

Write-Fichier 'frontend/src/app/shared/utils/format.ts' @'
/** Formatage d'un montant en FCFA : 189000 -> "189 000 FCFA". */
export function formatFcfa(amount: number | null | undefined): string {
  if (amount === null || amount === undefined) {
    return '—';
  }
  return amount.toLocaleString('fr-FR').replace(/ /g, ' ') + ' FCFA';
}
'@

# =====================================================================
Titre "Build et tests Angular"
# =====================================================================
Set-Location (Join-Path $Root 'frontend')
$env:NG_CLI_ANALYTICS = 'false'
npx ng test --watch=false
$testsFront = ($LASTEXITCODE -eq 0)
npx ng build
$buildFront = ($LASTEXITCODE -eq 0)
Set-Location $Root

# Redemarre le conteneur frontend (prise en compte si deja lance)
docker info *> $null
if ($LASTEXITCODE -eq 0) { docker compose restart frontend 2>$null }

# =====================================================================
Titre "Commit"
# =====================================================================
git add -A
git commit -q -m "feat: ecrans admin du catalogue (produits, formulaire, photos, categories) (J3)"
Info "Commit cree sur feature/catalogue-admin-ui"

if ($testsFront -and $buildFront) {
    git checkout -q develop
    git merge -q --no-ff feature/catalogue-admin-ui -m "Merge feature/catalogue-admin-ui dans develop"
    Info "Fusionne dans develop (build + tests OK)."
} else {
    Alerte "Tests front : $testsFront | Build front : $buildFront"
    Alerte "La branche n'est PAS fusionnee. Envoyez les erreurs ci-dessus."
}

Write-Host ""
Write-Host "  J3 complet. A tester (connecte en admin) :" -ForegroundColor Green
Write-Host "  Produits   : http://localhost:4200/admin/produits" -ForegroundColor Green
Write-Host "  Nouveau    : http://localhost:4200/admin/produits/nouveau" -ForegroundColor Green
Write-Host "  Categories : http://localhost:4200/admin/categories" -ForegroundColor Green
Write-Host "  (Creez un produit, puis ajoutez une vraie photo pour tester l'upload.)" -ForegroundColor Green
