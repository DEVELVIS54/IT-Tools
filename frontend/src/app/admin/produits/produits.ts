import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { Subject } from 'rxjs';
import { debounceTime, distinctUntilChanged } from 'rxjs/operators';
import { AdminCatalogService } from '../../core/services/admin-catalog.service';
import { Category, Paginated, ProductListItem } from '../../core/models/catalog';
import { formatFcfa } from '../../shared/utils/format';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-admin-produits',
  imports: [FormsModule, RouterLink],
  templateUrl: './produits.html',
  styleUrls: ['../admin.scss', './produits.scss'],
})
export class Produits implements OnInit {
  private readonly service = inject(AdminCatalogService);
  protected readonly fcfa = formatFcfa;

  protected readonly page = signal<Paginated<ProductListItem> | null>(null);
  protected readonly categories = signal<Category[]>([]);
  protected readonly loading = signal(false);
  protected readonly error = signal('');

  protected search = '';
  protected categoryFilter = '';
  protected stockFilter = '';
  protected activeFilter = '';
  private currentPage = 1;

  private readonly search$ = new Subject<void>();

  ngOnInit(): void {
    this.service.categories().subscribe({ next: (c) => this.categories.set(c) });
    this.search$.pipe(debounceTime(300), distinctUntilChanged()).subscribe(() => {
      this.currentPage = 1;
      this.load();
    });
    this.load();
  }

  onSearch(): void {
    this.search$.next();
  }

  onFilterChange(): void {
    this.currentPage = 1;
    this.load();
  }

  goTo(page: number): void {
    this.currentPage = page;
    this.load();
  }

  stockLabel(item: ProductListItem): { cls: string; text: string } {
    if (!item.in_stock) {
      return { cls: 'out', text: 'Rupture' };
    }
    return { cls: 'ok', text: 'En stock' };
  }

  remove(item: ProductListItem): void {
    if (!confirm(`Supprimer « ${item.name} » ? Il restera lié aux anciennes commandes.`)) {
      return;
    }
    this.service.deleteProduct(item.id).subscribe({
      next: () => this.load(),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  private load(): void {
    this.loading.set(true);
    this.error.set('');
    this.service
      .products({
        q: this.search,
        category: this.categoryFilter,
        stock_state: this.stockFilter,
        active: this.activeFilter,
        page: this.currentPage,
      })
      .subscribe({
        next: (page) => {
          this.page.set(page);
          this.loading.set(false);
        },
        error: (err) => {
          this.error.set(extractApiError(err).message);
          this.loading.set(false);
        },
      });
  }
}
