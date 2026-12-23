import { Component, computed, effect, inject, untracked } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { filter, map } from 'rxjs/operators';
import { NavigationEnd, Router, RouterOutlet } from '@angular/router';
import { Header } from './shared/header/header';
import { ChatWidget } from './shared/chat-widget/chat-widget';
import { Footer } from './shared/footer/footer';
import { SettingsService } from './core/services/settings.service';
import { AuthService } from './core/services/auth.service';
import { FavorisService } from './core/services/favoris.service';
import { CartService } from './core/services/cart.service';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, Header, ChatWidget, Footer],
  template: `
    <app-header />
    <main>
      <router-outlet />
    </main>
    @if (!espaceAdmin()) {
      <app-footer />
    }
    @if (!auth.isAdmin()) {
      <!-- Widget de chat chargé quand le navigateur est inactif : hors bundle initial -->
      @defer (on idle) {
        <app-chat-widget />
      }
    }
  `,
})
export class App {
  protected readonly auth = inject(AuthService);
  private readonly favoris = inject(FavorisService);
  private readonly cart = inject(CartService);
  private readonly settings = inject(SettingsService);
  private readonly router = inject(Router);

  /** Pas de pied de page dans l'espace d'administration. */
  protected readonly espaceAdmin = toSignal(
    this.router.events.pipe(
      filter((e): e is NavigationEnd => e instanceof NavigationEnd),
      map((e) => e.urlAfterRedirects.startsWith('/admin')),
    ),
    { initialValue: false },
  );

  constructor() {
    this.settings.load();
    // Panier au démarrage, puis à chaque connexion ou déconnexion : le serveur y
    // reprend les articles ajoutés avant la connexion
    const clientId = computed(() => this.auth.user()?.id ?? null);
    effect(() => {
      clientId();
      untracked(() => this.cart.load());
    });
    // Charge les favoris dès que le client est connu comme connecté
    effect(() => {
      if (this.auth.isLoggedIn()) {
        this.favoris.ensureLoaded();
      }
    });
  }
}
