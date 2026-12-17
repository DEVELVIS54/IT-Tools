import { Component, effect, inject, input, signal, untracked } from '@angular/core';
import { RouterLink } from '@angular/router';
import { FormsModule } from '@angular/forms';
import { CatalogService } from '../../core/services/catalog.service';
import { Product } from '../../core/models/catalog';
import { AuthService } from '../../core/services/auth.service';
import { FavorisService } from '../../core/services/favoris.service';
import { CartService } from '../../core/services/cart.service';
import { RecoService } from '../../core/services/reco.service';
import { ProductListItem } from '../../core/models/catalog';
import { CarteProduit } from '../../shared/carte-produit/carte-produit';
import { formatFcfa } from '../../shared/utils/format';
import { SettingsService } from '../../core/services/settings.service';

@Component({
  selector: 'app-fiche-produit',
  imports: [RouterLink, FormsModule, CarteProduit],
  templateUrl: './fiche-produit.html',
  styleUrl: './fiche-produit.scss',
})
export class FicheProduit {
  // Liaison d'entrée du routeur (withComponentInputBinding)
  readonly slug = input<string>('');

  private readonly catalog = inject(CatalogService);
  protected readonly auth = inject(AuthService);
  protected readonly favoris = inject(FavorisService);
  protected readonly cart = inject(CartService);
  private readonly reco = inject(RecoService);
  private readonly settings = inject(SettingsService);
  protected readonly fcfa = formatFcfa;

  protected readonly produit = signal<Product | null>(null);
  protected readonly imageActive = signal(0);
  protected readonly introuvable = signal(false);
  protected readonly quantite = signal(1);
  protected readonly ajoute = signal(false);
  protected readonly related = signal<ProductListItem[]>([]);
  protected readonly loading = signal(true);

  constructor() {
    // Recharge à chaque changement de slug : cliquer sur un produit lié depuis une fiche
    // changeait l'URL sans changer la page (composant réutilisé par le routeur).
    effect(() => {
      const slug = this.slug();
      untracked(() => this.charger(slug));
    });
  }

  private charger(slug: string): void {
    this.loading.set(true);
    this.introuvable.set(false);
    this.imageActive.set(0);
    this.quantite.set(1);
    this.related.set([]);
    if (typeof window !== 'undefined') {
      window.scrollTo({ top: 0 });
    }
    if (!slug) {
      this.introuvable.set(true);
      this.loading.set(false);
      return;
    }
    this.catalog.product(slug).subscribe({
      next: (p) => {
        this.produit.set(p);
        this.loading.set(false);
        this.reco.track({ type: 'view_product', product_id: p.id });
        this.reco.related(p.slug).subscribe({ next: (r) => this.related.set(r) });
      },
      error: () => {
        this.introuvable.set(true);
        this.loading.set(false);
      },
    });
  }

  get specsEntries(): [string, string][] {
    return Object.entries(this.produit()?.specs ?? {});
  }

  changerQuantite(delta: number): void {
    const p = this.produit();
    const max = p?.stock ?? 1;
    this.quantite.update((q) => Math.max(1, Math.min(q + delta, max)));
  }

  ajouterAuPanier(): void {
    const p = this.produit();
    if (!p || !p.in_stock) {
      return;
    }
    this.cart.add(p.id, this.quantite()).subscribe({
      next: () => {
        this.ajoute.set(true);
        this.reco.track({ type: 'add_to_cart', product_id: p.id });
        setTimeout(() => this.ajoute.set(false), 2000);
      },
    });
  }

  toggleFavori(): void {
    const p = this.produit();
    if (p) {
      this.favoris.toggle(p.id).subscribe();
    }
  }

  ajouterRelated(p: ProductListItem): void {
    this.reco.track({ type: 'add_to_cart', product_id: p.id });
  }

  whatsappLien(): string | null {
    return this.settings.whatsappLink(`Bonjour, je suis intéressé par : ${this.produit()?.name ?? ''}`);
  }

  telephoneLien(): string | null {
    return this.settings.phoneLink();
  }
}
