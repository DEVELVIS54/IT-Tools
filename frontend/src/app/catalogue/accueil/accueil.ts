import { Component, inject, OnInit, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { CatalogService } from '../../core/services/catalog.service';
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
  private readonly router = inject(Router);

  protected readonly categories = signal<Category[]>([]);
  protected readonly featured = signal<ProductListItem[]>([]);
  protected readonly loading = signal(true);

  ngOnInit(): void {
    this.catalog.categories().subscribe({ next: (c) => this.categories.set(c) });
    this.catalog.products({ featured: true, per_page: 8 }).subscribe({
      next: (page) => {
        this.featured.set(page.items);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  ajouterAuPanier(_produit: ProductListItem): void {
    // Le panier arrive au J5 ; pour l'instant on redirige vers la fiche produit
    this.router.navigate(['/produit', _produit.slug]);
  }
}
