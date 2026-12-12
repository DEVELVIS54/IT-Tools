# =====================================================================
#  IT Tools - J7 (suite) - Script 13 : chat et contact (Angular)
#  - Widget de chat flottant (temps reel via Laravel Echo + Reverb)
#  - Boutons WhatsApp et Appeler (numeros depuis /api/v1/settings)
#  - Messagerie admin (liste des conversations + fil, temps reel)
#  Prerequis : script 12 (back-end chat) passe et fusionne.
#  Lancement :  ittrun 13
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

Titre "Branche feature/chat-ui"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -q -m "chore: modifications locales avant J7 (UI)" }
git checkout -q develop; Check "git checkout develop"
git show-ref --verify --quiet refs/heads/feature/chat-ui
if ($LASTEXITCODE -eq 0) { git checkout -q feature/chat-ui } else { git checkout -q -b feature/chat-ui }
Check "branche"
Info "Branche : $(git branch --show-current)"

# Autorise la dependance CommonJS pusher-js (supprime l'avertissement de build)
Titre "Configuration du build (pusher-js)"
$ngJson = Join-Path $Root 'frontend\angular.json'
$ng = Get-Content $ngJson -Raw
if ($ng -notmatch 'allowedCommonJsDependencies') {
    $ng = $ng -replace '("options"\s*:\s*\{)(\s*"outputPath")', '$1' + "`n            `"allowedCommonJsDependencies`": [`"pusher-js`"]," + '$2'
    [System.IO.File]::WriteAllText($ngJson, $ng, (New-Object System.Text.UTF8Encoding($false)))
    Info "allowedCommonJsDependencies ajoute"
} else {
    Info "allowedCommonJsDependencies deja present"
}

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

Write-Fichier 'frontend/src/app/admin/messagerie/messagerie.html' @'
<div class="page-head">
  <h1>Messages</h1>
</div>

<div class="messagerie">
  <aside class="conversations">
    @for (c of conversations(); track c.id) {
      <button type="button" class="conv" [class.active]="activeId() === c.id" (click)="ouvrir(c)">
        <div class="ligne1">
          <span class="nom">{{ c.client_name }}</span>
          @if (c.unread > 0) { <span class="pastille">{{ c.unread }}</span> }
        </div>
        <span class="apercu">{{ c.last_message }}</span>
      </button>
    } @empty {
      <p class="vide">Aucune conversation.</p>
    }
  </aside>

  <section class="fil-wrap">
    @if (activeId()) {
      <div class="fil-tete">{{ activeName() }}</div>
      <div class="fil">
        @for (m of messages(); track m.id) {
          <div class="bulle" [class.admin]="m.is_admin" [class.client]="!m.is_admin">{{ m.body }}</div>
        }
      </div>
      <form class="saisie" (ngSubmit)="envoyer()">
        <input type="text" placeholder="Votre réponse…" [(ngModel)]="brouillon" name="rep" autocomplete="off" />
        <button type="submit" class="btn btn-primary">Envoyer</button>
      </form>
    } @else {
      <p class="choisir">Sélectionnez une conversation.</p>
    }
  </section>
</div>
'@

Write-Fichier 'frontend/src/app/admin/messagerie/messagerie.scss' @'
.messagerie {
  display: grid;
  grid-template-columns: 280px 1fr;
  gap: 0;
  border: 1px solid var(--itt-border);
  border-radius: var(--itt-radius);
  overflow: hidden;
  height: 560px;

  @media (max-width: 720px) {
    grid-template-columns: 1fr;
  }
}

.conversations {
  border-right: 1px solid var(--itt-border);
  overflow-y: auto;

  .conv {
    width: 100%;
    text-align: left;
    background: none;
    border: none;
    border-bottom: 1px solid var(--itt-border);
    padding: 14px 16px;
    cursor: pointer;
    display: flex;
    flex-direction: column;
    gap: 4px;

    &:hover {
      background: var(--itt-grey-bg);
    }

    &.active {
      background: var(--itt-green-soft);
    }

    .ligne1 {
      display: flex;
      justify-content: space-between;
      align-items: center;
    }

    .nom {
      font-weight: 700;
    }

    .apercu {
      color: var(--itt-muted);
      font-size: 0.85rem;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    .pastille {
      background: var(--itt-green);
      color: #fff;
      font-size: 0.72rem;
      font-weight: 700;
      min-width: 18px;
      height: 18px;
      border-radius: 9px;
      display: inline-grid;
      place-items: center;
      padding: 0 5px;
    }
  }
}

.fil-wrap {
  display: flex;
  flex-direction: column;
}

.fil-tete {
  padding: 14px 16px;
  border-bottom: 1px solid var(--itt-border);
  font-weight: 700;
}

.fil {
  flex: 1;
  overflow-y: auto;
  padding: 16px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  background: var(--itt-grey-bg);
}

.bulle {
  max-width: 70%;
  padding: 8px 12px;
  border-radius: 14px;
  font-size: 0.9rem;

  &.client {
    align-self: flex-start;
    background: #fff;
    border: 1px solid var(--itt-border);
  }

  &.admin {
    align-self: flex-end;
    background: var(--itt-green);
    color: #fff;
  }
}

.saisie {
  display: flex;
  gap: 8px;
  padding: 12px 16px;
  border-top: 1px solid var(--itt-border);

  input {
    flex: 1;
    padding: 10px 14px;
    border: 1.5px solid var(--itt-border);
    border-radius: var(--itt-radius-pill);
    font: inherit;
  }

  .btn {
    padding: 10px 20px;
  }
}

.choisir,
.vide {
  color: var(--itt-muted);
  padding: 40px 16px;
  text-align: center;
}
'@

Write-Fichier 'frontend/src/app/admin/messagerie/messagerie.ts' @'
import { Component, inject, OnDestroy, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ChatService } from '../../core/services/chat.service';
import { EchoService } from '../../core/services/echo.service';
import { ChatMessage, Conversation } from '../../core/models/chat';

@Component({
  selector: 'app-messagerie',
  imports: [FormsModule],
  templateUrl: './messagerie.html',
  styleUrls: ['../admin.scss', './messagerie.scss'],
})
export class Messagerie implements OnInit, OnDestroy {
  private readonly chat = inject(ChatService);
  private readonly echo = inject(EchoService);

  protected readonly conversations = signal<Conversation[]>([]);
  protected readonly messages = signal<ChatMessage[]>([]);
  protected readonly activeId = signal<number | null>(null);
  protected readonly activeName = signal('');
  protected brouillon = '';
  private detache?: () => void;

  ngOnInit(): void {
    this.charger();
  }

  ngOnDestroy(): void {
    this.detache?.();
  }

  charger(): void {
    this.chat.conversations().subscribe({ next: (c) => this.conversations.set(c) });
  }

  ouvrir(c: Conversation): void {
    this.detache?.();
    this.activeId.set(c.id);
    this.activeName.set(c.client_name ?? 'Client');
    this.chat.conversation(c.id).subscribe({
      next: (thread) => {
        this.messages.set(thread.messages);
        this.ecouter(c.id);
        this.charger();
      },
    });
  }

  private ecouter(id: number): void {
    try {
      this.detache = this.echo.listenToConversation(id, (payload) => {
        const m = payload as ChatMessage;
        if (m.is_admin === false) {
          this.messages.update((list) => [...list, m]);
        }
      });
    } catch {
      /* temps réel indisponible, non bloquant */
    }
  }

  envoyer(): void {
    const body = this.brouillon.trim();
    const id = this.activeId();
    if (!body || !id) {
      return;
    }
    this.brouillon = '';
    this.chat.reply(id, body).subscribe({
      next: (m) => this.messages.update((list) => [...list, m]),
    });
  }
}
'@

Write-Fichier 'frontend/src/app/app.ts' @'
import { Component, effect, inject } from '@angular/core';
import { RouterOutlet } from '@angular/router';
import { Header } from './shared/header/header';
import { ChatWidget } from './shared/chat-widget/chat-widget';
import { SettingsService } from './core/services/settings.service';
import { AuthService } from './core/services/auth.service';
import { FavorisService } from './core/services/favoris.service';
import { CartService } from './core/services/cart.service';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, Header, ChatWidget],
  template: `
    <app-header />
    <router-outlet />
    @if (!auth.isAdmin()) {
      <app-chat-widget />
    }
  `,
})
export class App {
  protected readonly auth = inject(AuthService);
  private readonly favoris = inject(FavorisService);
  private readonly cart = inject(CartService);
  private readonly settings = inject(SettingsService);

  constructor() {
    // Charge le panier et les paramètres publics au démarrage
    this.cart.load();
    this.settings.load();
    // Charge les favoris dès que le client est connu comme connecté
    effect(() => {
      if (this.auth.isLoggedIn()) {
        this.favoris.ensureLoaded();
      }
    });
  }
}
'@

Write-Fichier 'frontend/src/app/core/models/chat.ts' @'
export interface ChatMessage {
  id: number;
  conversation_id: number;
  sender_id: number;
  is_admin: boolean;
  body: string;
  read_at?: string | null;
  created_at: string;
}

export interface Conversation {
  id: number;
  user_id: number;
  client_name: string | null;
  last_message: string | null;
  last_message_at: string | null;
  unread: number;
}

export interface ShopSettings {
  shop_name: string;
  slogan: string | null;
  announcement: string | null;
  contact_phone: string | null;
  contact_whatsapp: string | null;
  contact_email: string | null;
  shipping_fee: number;
  free_shipping_threshold: number;
}
'@

Write-Fichier 'frontend/src/app/core/services/chat.service.ts' @'
import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { ChatMessage, Conversation } from '../models/chat';

interface ChatThread {
  conversation_id: number;
  client_name?: string;
  messages: ChatMessage[];
}

/** Chat : côté client et côté admin. */
@Injectable({ providedIn: 'root' })
export class ChatService {
  private readonly http = inject(HttpClient);
  private readonly api = environment.apiUrl;

  /* ---- Client ---- */
  myThread(): Observable<ChatThread> {
    return this.http.get<ApiResponse<ChatThread>>(`${this.api}/chat`).pipe(map((r) => r.data));
  }

  send(body: string): Observable<ChatMessage> {
    return this.http.post<ApiResponse<ChatMessage>>(`${this.api}/chat`, { body }).pipe(map((r) => r.data));
  }

  /* ---- Admin ---- */
  conversations(): Observable<Conversation[]> {
    return this.http
      .get<ApiResponse<Conversation[]>>(`${this.api}/admin/chat/conversations`)
      .pipe(map((r) => r.data));
  }

  conversation(id: number): Observable<ChatThread> {
    return this.http
      .get<ApiResponse<ChatThread>>(`${this.api}/admin/chat/conversations/${id}`)
      .pipe(map((r) => r.data));
  }

  reply(id: number, body: string): Observable<ChatMessage> {
    return this.http
      .post<ApiResponse<ChatMessage>>(`${this.api}/admin/chat/conversations/${id}/reply`, { body })
      .pipe(map((r) => r.data));
  }
}
'@

Write-Fichier 'frontend/src/app/core/services/echo.service.ts' @'
import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import Echo from 'laravel-echo';
import Pusher from 'pusher-js';
import { environment } from '../../../environments/environment';

type EchoInstance = Echo<'reverb'>;

/**
 * Connexion temps réel au serveur Reverb (WebSocket).
 * L'autorisation des canaux privés passe par HttpClient : le jeton XSRF et le
 * cookie de session sont donc envoyés automatiquement (Sanctum).
 */
@Injectable({ providedIn: 'root' })
export class EchoService {
  private readonly http = inject(HttpClient);
  private echo: EchoInstance | null = null;

  private instance(): EchoInstance {
    if (this.echo) {
      return this.echo;
    }
    (window as unknown as { Pusher: typeof Pusher }).Pusher = Pusher;

    this.echo = new Echo({
      broadcaster: 'reverb',
      key: environment.reverb.key,
      wsHost: environment.reverb.host,
      wsPort: environment.reverb.port,
      wssPort: environment.reverb.port,
      forceTLS: environment.reverb.scheme === 'https',
      enabledTransports: ['ws', 'wss'],
      authorizer: (channel) => ({
        authorize: (socketId, callback) => {
          firstValueFrom(
            this.http.post<{ auth: string }>('/broadcasting/auth', {
              socket_id: socketId,
              channel_name: channel.name,
            }),
          )
            .then((data) => callback(null, data))
            .catch((error) => callback(error instanceof Error ? error : new Error('auth'), null));
        },
      }),
    });
    return this.echo;
  }

  /** Écoute l'événement message.sent sur le canal privé d'une conversation. */
  listenToConversation(conversationId: number, onMessage: (payload: unknown) => void): () => void {
    const name = `conversation.${conversationId}`;
    this.instance().private(name).listen('.message.sent', onMessage);

    return () => {
      try {
        this.instance().leave(name);
      } catch {
        /* ignore */
      }
    };
  }

  disconnect(): void {
    this.echo?.disconnect();
    this.echo = null;
  }
}
'@

Write-Fichier 'frontend/src/app/core/services/settings.service.ts' @'
import { HttpClient } from '@angular/common/http';
import { inject, Injectable, signal } from '@angular/core';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { ShopSettings } from '../models/chat';

/** Paramètres publics de la boutique (contact, bandeau, livraison). */
@Injectable({ providedIn: 'root' })
export class SettingsService {
  private readonly http = inject(HttpClient);
  private readonly settingsSig = signal<ShopSettings | null>(null);

  readonly settings = this.settingsSig.asReadonly();

  load(): void {
    this.http.get<ApiResponse<ShopSettings>>(`${environment.apiUrl}/settings`).subscribe({
      next: (res) => this.settingsSig.set(res.data),
      error: () => {},
    });
  }

  whatsappLink(message = 'Bonjour, je vous contacte depuis IT Tools.'): string | null {
    const num = this.settingsSig()?.contact_whatsapp?.replace(/[^0-9]/g, '');
    return num ? `https://wa.me/${num}?text=${encodeURIComponent(message)}` : null;
  }

  phoneLink(): string | null {
    const num = this.settingsSig()?.contact_phone?.replace(/[^0-9+]/g, '');
    return num ? `tel:${num}` : null;
  }
}
'@

Write-Fichier 'frontend/src/app/shared/chat-widget/chat-widget.html' @'
<div class="chat-widget">
  @if (ouvert()) {
    <div class="panneau">
      <div class="entete">
        <span>Besoin d'aide ?</span>
        <button type="button" (click)="basculer()" aria-label="Fermer">✕</button>
      </div>

      <div class="contact">
        @if (whatsapp(); as w) {
          <a [href]="w" target="_blank" rel="noopener" class="btn-contact wa">WhatsApp</a>
        }
        @if (telephone(); as t) {
          <a [href]="t" class="btn-contact tel">Appeler</a>
        }
      </div>

      @if (auth.isLoggedIn()) {
        @if (indisponible()) {
          <p class="indispo">Chat momentanément indisponible. Utilisez WhatsApp ou l'appel.</p>
        }
        <div class="fil">
          @for (m of messages(); track m.id) {
            <div class="bulle" [class.moi]="!m.is_admin && m.sender_id === auth.user()?.id" [class.admin]="m.is_admin">
              {{ m.body }}
            </div>
          } @empty {
            <p class="vide">Écrivez-nous, nous répondons vite.</p>
          }
        </div>
        <form class="saisie" (ngSubmit)="envoyer()">
          <input type="text" placeholder="Votre message…" [(ngModel)]="brouillon" name="msg" autocomplete="off" />
          <button type="submit" aria-label="Envoyer">➤</button>
        </form>
      } @else {
        <p class="connexion">
          <a routerLink="/connexion">Connectez-vous</a> pour discuter avec nous, ou joignez-nous par WhatsApp / appel.
        </p>
      }
    </div>
  }

  <button type="button" class="bouton" (click)="basculer()" [class.actif]="ouvert()" aria-label="Ouvrir le chat">
    {{ ouvert() ? '✕' : '💬' }}
  </button>
</div>
'@

Write-Fichier 'frontend/src/app/shared/chat-widget/chat-widget.scss' @'
.chat-widget {
  position: fixed;
  right: 20px;
  bottom: 20px;
  z-index: 100;
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 12px;
}

.bouton {
  width: 56px;
  height: 56px;
  border-radius: 50%;
  border: none;
  background: var(--itt-green);
  color: #fff;
  font-size: 1.5rem;
  box-shadow: 0 8px 24px rgba(20, 108, 60, 0.4);
  cursor: pointer;

  &.actif {
    background: var(--itt-dark);
  }
}

.panneau {
  width: 320px;
  max-width: calc(100vw - 40px);
  background: #fff;
  border-radius: var(--itt-radius);
  box-shadow: 0 16px 48px rgba(17, 20, 24, 0.22);
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

.entete {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px;
  background: var(--itt-green);
  color: #fff;
  font-weight: 700;

  button {
    background: none;
    border: none;
    color: #fff;
    font-size: 1rem;
  }
}

.contact {
  display: flex;
  gap: 8px;
  padding: 12px 16px;
  border-bottom: 1px solid var(--itt-border);

  .btn-contact {
    flex: 1;
    text-align: center;
    padding: 8px;
    border-radius: var(--itt-radius-sm);
    font-weight: 700;
    font-size: 0.85rem;

    &.wa {
      background: #25d366;
      color: #fff;
    }

    &.tel {
      background: var(--itt-green-soft);
      color: var(--itt-green-dark);
    }
  }
}

.fil {
  height: 260px;
  overflow-y: auto;
  padding: 14px 16px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  background: var(--itt-grey-bg);
}

.bulle {
  max-width: 80%;
  padding: 8px 12px;
  border-radius: 14px;
  font-size: 0.9rem;
  line-height: 1.35;

  &.admin {
    align-self: flex-start;
    background: #fff;
    border: 1px solid var(--itt-border);
  }

  &.moi {
    align-self: flex-end;
    background: var(--itt-green);
    color: #fff;
  }
}

.vide,
.indispo,
.connexion {
  color: var(--itt-muted);
  font-size: 0.88rem;
  padding: 16px;
  text-align: center;

  a {
    color: var(--itt-green);
    font-weight: 700;
  }
}

.indispo {
  color: var(--itt-status-pending);
  padding: 8px 16px;
}

.saisie {
  display: flex;
  border-top: 1px solid var(--itt-border);

  input {
    flex: 1;
    border: none;
    padding: 12px 16px;
    font: inherit;

    &:focus {
      outline: none;
    }
  }

  button {
    border: none;
    background: var(--itt-green);
    color: #fff;
    padding: 0 18px;
    font-size: 1rem;
  }
}
'@

Write-Fichier 'frontend/src/app/shared/chat-widget/chat-widget.ts' @'
import { Component, inject, OnDestroy, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { ChatService } from '../../core/services/chat.service';
import { EchoService } from '../../core/services/echo.service';
import { SettingsService } from '../../core/services/settings.service';
import { ChatMessage } from '../../core/models/chat';

@Component({
  selector: 'app-chat-widget',
  imports: [FormsModule, RouterLink],
  templateUrl: './chat-widget.html',
  styleUrl: './chat-widget.scss',
})
export class ChatWidget implements OnInit, OnDestroy {
  protected readonly auth = inject(AuthService);
  protected readonly settings = inject(SettingsService);
  private readonly chat = inject(ChatService);
  private readonly echo = inject(EchoService);

  protected readonly ouvert = signal(false);
  protected readonly messages = signal<ChatMessage[]>([]);
  protected readonly indisponible = signal(false);
  protected brouillon = '';
  private conversationId: number | null = null;
  private detache?: () => void;

  ngOnInit(): void {
    this.settings.load();
  }

  ngOnDestroy(): void {
    this.detache?.();
  }

  basculer(): void {
    this.ouvert.update((v) => !v);
    if (this.ouvert() && this.auth.isLoggedIn() && this.conversationId === null) {
      this.chargerChat();
    }
  }

  private chargerChat(): void {
    this.chat.myThread().subscribe({
      next: (thread) => {
        this.conversationId = thread.conversation_id;
        this.messages.set(thread.messages);
        this.ecouter(thread.conversation_id);
      },
      error: () => this.indisponible.set(true),
    });
  }

  private ecouter(conversationId: number): void {
    try {
      this.detache = this.echo.listenToConversation(conversationId, (payload) => {
        const m = payload as ChatMessage;
        // N'ajoute que les messages des autres (les miens sont déjà affichés)
        if (m.sender_id !== this.auth.user()?.id) {
          this.messages.update((list) => [...list, m]);
        }
      });
    } catch {
      this.indisponible.set(true);
    }
  }

  envoyer(): void {
    const body = this.brouillon.trim();
    if (!body) {
      return;
    }
    this.brouillon = '';
    this.chat.send(body).subscribe({
      next: (m) => this.messages.update((list) => [...list, m]),
      error: () => this.indisponible.set(true),
    });
  }

  whatsapp(): string | null {
    return this.settings.whatsappLink();
  }

  telephone(): string | null {
    return this.settings.phoneLink();
  }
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

docker info *> $null
if ($LASTEXITCODE -eq 0) { docker compose restart frontend }

Titre "Commit"
git add -A
git commit -q -m "feat: widget de chat temps reel, boutons WhatsApp/Appeler, messagerie admin (J7)"
Info "Commit cree sur feature/chat-ui"

if ($testsFront -and $buildFront) {
    git checkout -q develop
    git merge -q --no-ff feature/chat-ui -m "Merge feature/chat-ui dans develop"
    Info "Fusionne dans develop (build + tests OK)."
} else {
    Alerte "Tests front : $testsFront | Build front : $buildFront"
    Alerte "La branche n'est PAS fusionnee. Envoyez les erreurs ci-dessus."
}

Write-Host ""
Write-Host "  J7 complet. A tester (le premier chargement du front peut prendre 1-2 min) :" -ForegroundColor Green
Write-Host "  Client : bouton de chat en bas a droite du site (connecte)" -ForegroundColor Green
Write-Host "  Ouvrez deux navigateurs : client + admin (http://localhost:4200/admin/messages)" -ForegroundColor Green
Write-Host "  Envoyez un message d'un cote, il doit apparaitre en temps reel de l'autre" -ForegroundColor Green
Write-Host "  Boutons WhatsApp / Appeler dans le widget (numeros dans l'admin Parametres plus tard)" -ForegroundColor Green
