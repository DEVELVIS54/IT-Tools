import { Component, computed, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CatalogService } from '../../core/services/catalog.service';
import { CartService } from '../../core/services/cart.service';
import { RecoService } from '../../core/services/reco.service';
import { Category, ProductListItem } from '../../core/models/catalog';
import { CarteProduit } from '../../shared/carte-produit/carte-produit';
import { formatFcfa } from '../../shared/utils/format';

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
  private readonly vitrine = signal<ProductListItem[]>([]);

  /** Deux rangées de produits avec photo, dupliquées pour un défilement sans couture. */
  protected readonly rangees = computed(() => {
    const avecPhoto = this.vitrine().filter((p) => p.image?.url_small);
    const moitie = Math.ceil(avecPhoto.length / 2);
    return [avecPhoto.slice(0, moitie), avecPhoto.slice(moitie)].map((r) => [...r, ...r]);
  });

  protected readonly prix = formatFcfa;

  ngOnInit(): void {
    this.catalog.categories().subscribe({ next: (c) => this.categories.set(c) });
    this.catalog.products({ per_page: 24, sort: 'recent' }).subscribe({ next: (page) => this.vitrine.set(page.items) });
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
