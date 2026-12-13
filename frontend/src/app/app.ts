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
