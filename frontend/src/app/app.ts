import { Component, effect, inject } from '@angular/core';
import { RouterOutlet } from '@angular/router';
import { Header } from './shared/header/header';
import { AuthService } from './core/services/auth.service';
import { FavorisService } from './core/services/favoris.service';
import { CartService } from './core/services/cart.service';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, Header],
  template: `
    <app-header />
    <router-outlet />
  `,
})
export class App {
  private readonly auth = inject(AuthService);
  private readonly favoris = inject(FavorisService);
  private readonly cart = inject(CartService);

  constructor() {
    // Charge le panier au démarrage (visiteur ou client)
    this.cart.load();
    // Charge les favoris dès que le client est connu comme connecté
    effect(() => {
      if (this.auth.isLoggedIn()) {
        this.favoris.ensureLoaded();
      }
    });
  }
}
