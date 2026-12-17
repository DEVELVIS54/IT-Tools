import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute } from '@angular/router';
import { combineLatest, Subject } from 'rxjs';
import { debounceTime } from 'rxjs/operators';
import { CatalogService } from '../../core/services/catalog.service';
import { RecoService } from '../../core/services/reco.service';
import { Brand, Category, Paginated, ProductListItem } from '../../core/models/catalog';
import { CarteProduit } from '../../shared/carte-produit/carte-produit';

type Tri = 'populaire' | 'recent' | 'prix_asc' | 'prix_desc' | 'nom';
const TRIS: Tri[] = ['populaire', 'recent', 'prix_asc', 'prix_desc', 'nom'];

@Component({
  selector: 'app-liste',
  imports: [FormsModule, CarteProduit],
  templateUrl: './liste.html',
  styleUrl: './liste.scss',
})
export class Liste implements OnInit {
  private readonly catalog = inject(CatalogService);
  private readonly route = inject(ActivatedRoute);
  private readonly reco = inject(RecoService);

  protected readonly page = signal<Paginated<ProductListItem> | null>(null);
  protected readonly brands = signal<Brand[]>([]);
  protected readonly categorie = signal<Category | null>(null);
  protected readonly loading = signal(false);
  /** Sur mobile, les filtres sont repliés derrière un bouton. */
  protected readonly filtresOuverts = signal(false);

  protected recherche = '';
  protected tri: Tri = 'populaire';
  protected prixMin: number | null = null;
  protected prixMax: number | null = null;
  protected enStock = false;
  protected marquesChoisies = new Set<string>();
  private categorieSlug: string | null = null;
  private currentPage = 1;

  private readonly recherche$ = new Subject<void>();

  ngOnInit(): void {
    this.catalog.brands().subscribe({ next: (b) => this.brands.set(b) });
    this.recherche$.pipe(debounceTime(300)).subscribe(() => this.recharger());

    combineLatest([this.route.paramMap, this.route.queryParamMap]).subscribe(([params, q]) => {
      this.recherche = q.get('q') ?? '';
      const marques = q.get('brand');
      if (marques) {
        this.marquesChoisies = new Set(marques.split(',').filter(Boolean));
      }
      const sort = q.get('sort') as Tri | null;
      this.tri = sort && TRIS.includes(sort) ? sort : 'populaire';
      this.categorieSlug = params.get('slug');
      this.categorie.set(null);
      if (this.categorieSlug) {
        this.catalog.categories().subscribe({
          next: (cats) => {
            const cat = cats.find((c) => c.slug === this.categorieSlug) ?? null;
            this.categorie.set(cat);
            if (cat) {
              this.reco.track({ type: 'view_category', category_id: cat.id });
            }
          },
        });
      }
      this.currentPage = 1;
      this.charger();
    });
  }

  onRecherche(): void {
    this.recherche$.next();
  }

  recharger(): void {
    this.currentPage = 1;
    this.charger();
  }

  basculerMarque(slug: string): void {
    this.marquesChoisies.has(slug) ? this.marquesChoisies.delete(slug) : this.marquesChoisies.add(slug);
    this.recharger();
  }

  reinitialiser(): void {
    this.recherche = '';
    this.prixMin = null;
    this.prixMax = null;
    this.enStock = false;
    this.marquesChoisies.clear();
    this.tri = 'populaire';
    this.recharger();
  }

  goTo(page: number): void {
    this.currentPage = page;
    this.charger();
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }


  private charger(): void {
    this.loading.set(true);
    this.catalog
      .products({
        q: this.recherche,
        category: this.categorieSlug ?? undefined,
        brand: this.marquesChoisies.size ? [...this.marquesChoisies].join(',') : undefined,
        price_min: this.prixMin ?? undefined,
        price_max: this.prixMax ?? undefined,
        in_stock: this.enStock,
        sort: this.tri,
        page: this.currentPage,
      })
      .subscribe({
        next: (page) => {
          this.page.set(page);
          this.loading.set(false);
        },
        error: () => this.loading.set(false),
      });
  }
}
