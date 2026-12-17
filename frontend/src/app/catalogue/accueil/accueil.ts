import { Component, computed, DestroyRef, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CatalogService } from '../../core/services/catalog.service';
import { RecoService } from '../../core/services/reco.service';
import { Brand, Category, ProductListItem } from '../../core/models/catalog';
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
  private readonly reco = inject(RecoService);
  private readonly destroyRef = inject(DestroyRef);

  protected readonly categories = signal<Category[]>([]);
  protected readonly featured = signal<ProductListItem[]>([]);
  protected readonly forYou = signal<ProductListItem[]>([]);
  protected readonly marques = signal<Brand[]>([]);
  protected readonly loading = signal(true);
  private readonly tous = signal<ProductListItem[]>([]);

  protected readonly prix = formatFcfa;
  protected readonly heroIndex = signal(0);

  private readonly avecPhoto = computed(() => this.tous().filter((p) => p.image?.url_small));

  /** Produits de la bannière : les produits phares (mis en avant, les plus chers d'abord). */
  protected readonly heroProduits = computed(() => {
    const liste = [...this.avecPhoto()].sort((a, b) => Number(b.is_featured) - Number(a.is_featured) || b.price - a.price);
    return liste.slice(0, 4);
  });

  /** Photo en grande taille pour la bannière (les photos du catalogue existent en 500 px et 1000 px). */
  protected grande(url: string): string {
    return url.startsWith('/produits/') ? url.replace(/-500\.webp$/, '.webp') : url;
  }
  protected readonly heroProduit = computed(() => this.heroProduits()[this.heroIndex()] ?? null);

  /** Une photo de produit par catégorie. */
  protected readonly categoriesAvecImage = computed(() => {
    // Le produit le plus représentatif (le plus cher) de chaque catégorie
    const parCat = new Map<string, string>();
    for (const p of [...this.avecPhoto()].sort((a, b) => b.price - a.price)) {
      const slug = p.category?.slug;
      if (slug && !parCat.has(slug)) {
        parCat.set(slug, p.image!.url_small);
      }
    }
    return this.categories().map((c) => ({ ...c, photo: parCat.get(c.slug) ?? null }));
  });

  private readonly enPromo = computed(() =>
    [...this.avecPhoto()].filter((p) => p.discount_percent).sort((a, b) => b.discount_percent! - a.discount_percent!),
  );
  /** Visuel de la bannière promo : un produit phare en promotion (plus parlant qu'un câble). */
  protected readonly promo = computed(() => this.enPromo().find((p) => p.price >= 100000) ?? this.enPromo()[0] ?? null);
  protected readonly remiseMax = computed(() => this.enPromo()[0]?.discount_percent ?? 0);
  protected readonly nouveautes = computed(() => this.tous().slice(0, 8));

  ngOnInit(): void {
    this.catalog.categories().subscribe({ next: (c) => this.categories.set(c) });
    this.catalog.brands().subscribe({ next: (b) => this.marques.set(b.filter((m) => (m.products_count ?? 1) > 0)) });
    this.catalog.products({ per_page: 24, sort: 'recent' }).subscribe({ next: (page) => this.tous.set(page.items) });
    this.reco.forYou().subscribe({ next: (p) => this.forYou.set(p.slice(0, 8)) });
    this.catalog.products({ featured: true, per_page: 8 }).subscribe({
      next: (page) => {
        this.featured.set(page.items);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });

    // Défilement automatique de la bannière (arrêté si l'utilisateur préfère moins d'animations)
    const reduit = typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (!reduit) {
      const id = setInterval(() => {
        const n = this.heroProduits().length;
        if (n > 1) {
          this.heroIndex.update((i) => (i + 1) % n);
        }
      }, 5000);
      this.destroyRef.onDestroy(() => clearInterval(id));
    }
  }

  choisirHero(i: number): void {
    this.heroIndex.set(i);
  }
}
