import { Component, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CatalogService } from '../../core/services/catalog.service';
import { CartService } from '../../core/services/cart.service';
import { RecoService } from '../../core/services/reco.service';
import { Category, ProductListItem } from '../../core/models/catalog';
import { CarteProduit } from '../../shared/carte-produit/carte-produit';

@Component({
  selector: 'app-accueil',
  imports: [RouterLink, CarteProduit],
  templateUrl: './accueil.html',
  styleUrl: './accueil.scss',
})
export class Accueil implements OnInit {
  private readonly catalog = inject(CatalogService);
  private readonly cart = inject(CartService);
  private readonly reco = inject(RecoService);

  protected readonly categories = signal<Category[]>([]);
  protected readonly featured = signal<ProductListItem[]>([]);
  protected readonly forYou = signal<ProductListItem[]>([]);
  protected readonly loading = signal(true);

  ngOnInit(): void {
    this.catalog.categories().subscribe({ next: (c) => this.categories.set(c) });
    this.reco.forYou().subscribe({ next: (p) => this.forYou.set(p) });
    this.catalog.products({ featured: true, per_page: 8 }).subscribe({
      next: (page) => {
        this.featured.set(page.items);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  ajouterAuPanier(produit: ProductListItem): void {
    this.cart.add(produit.id).subscribe();
  }
}
