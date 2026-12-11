import { Component, inject, input, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CatalogService } from '../../core/services/catalog.service';
import { Product } from '../../core/models/catalog';
import { AuthService } from '../../core/services/auth.service';
import { FavorisService } from '../../core/services/favoris.service';
import { formatFcfa } from '../../shared/utils/format';

@Component({
  selector: 'app-fiche-produit',
  imports: [RouterLink],
  templateUrl: './fiche-produit.html',
  styleUrl: './fiche-produit.scss',
})
export class FicheProduit implements OnInit {
  // Liaison d'entrée du routeur (withComponentInputBinding)
  readonly slug = input<string>('');

  private readonly catalog = inject(CatalogService);
  protected readonly auth = inject(AuthService);
  protected readonly favoris = inject(FavorisService);
  protected readonly fcfa = formatFcfa;

  protected readonly produit = signal<Product | null>(null);
  protected readonly imageActive = signal(0);
  protected readonly introuvable = signal(false);
  protected readonly loading = signal(true);

  ngOnInit(): void {
    const slug = this.slug();
    if (!slug) {
      this.introuvable.set(true);
      this.loading.set(false);
      return;
    }
    this.catalog.product(slug).subscribe({
      next: (p) => {
        this.produit.set(p);
        this.loading.set(false);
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

  toggleFavori(): void {
    const p = this.produit();
    if (p) {
      this.favoris.toggle(p.id).subscribe();
    }
  }

  whatsappLien(): string {
    const p = this.produit();
    const texte = encodeURIComponent(`Bonjour, je suis intéressé par : ${p?.name}`);
    return `https://wa.me/22600000000?text=${texte}`;
  }
}
