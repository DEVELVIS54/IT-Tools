import { Component, inject, input, output, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { ProductListItem } from '../../core/models/catalog';
import { AuthService } from '../../core/services/auth.service';
import { CartService } from '../../core/services/cart.service';
import { FavorisService } from '../../core/services/favoris.service';
import { formatFcfa } from '../utils/format';

/** Carte produit : la carte ajoute elle-même au panier et affiche le résultat. */
@Component({
  selector: 'app-carte-produit',
  imports: [RouterLink],
  templateUrl: './carte-produit.html',
  styleUrl: './carte-produit.scss',
})
export class CarteProduit {
  readonly produit = input.required<ProductListItem>();
  /** Émis une fois le produit ajouté au panier. */
  readonly ajoute = output<ProductListItem>();

  protected readonly auth = inject(AuthService);
  protected readonly favoris = inject(FavorisService);
  private readonly cart = inject(CartService);
  private readonly router = inject(Router);
  protected readonly fcfa = formatFcfa;

  protected readonly etat = signal<'repos' | 'envoi' | 'ok' | 'erreur'>('repos');

  ajouterAuPanier(): void {
    const p = this.produit();
    this.etat.set('envoi');
    this.cart.add(p.id).subscribe({
      next: () => {
        this.etat.set('ok');
        this.ajoute.emit(p);
        setTimeout(() => this.etat.set('repos'), 1800);
      },
      error: () => this.etat.set('erreur'),
    });
  }

  toggleFavori(): void {
    // Visiteur non connecté : le cœur mène à la connexion au lieu de ne rien faire
    if (!this.auth.isLoggedIn()) {
      void this.router.navigate(['/connexion'], { queryParams: { retour: this.router.url } });
      return;
    }
    this.favoris.toggle(this.produit().id).subscribe();
  }
}
