import { Component, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CartService } from '../core/services/cart.service';
import { AuthService } from '../core/services/auth.service';
import { formatFcfa } from '../shared/utils/format';
import { extractApiError } from '../shared/utils/api-error';

@Component({
  selector: 'app-panier',
  imports: [RouterLink],
  templateUrl: './panier.html',
  styleUrl: './panier.scss',
})
export class Panier implements OnInit {
  protected readonly cart = inject(CartService);
  protected readonly auth = inject(AuthService);
  protected readonly fcfa = formatFcfa;
  protected readonly error = signal('');

  ngOnInit(): void {
    this.cart.load();
  }

  changerQte(productId: number, quantity: number): void {
    if (quantity < 0) {
      return;
    }
    this.cart.updateQty(productId, quantity).subscribe({ error: (e) => this.error.set(extractApiError(e).message) });
  }

  retirer(productId: number): void {
    this.cart.remove(productId).subscribe({ error: (e) => this.error.set(extractApiError(e).message) });
  }

  vider(): void {
    if (confirm('Vider tout le panier ?')) {
      this.cart.clear().subscribe();
    }
  }
}
