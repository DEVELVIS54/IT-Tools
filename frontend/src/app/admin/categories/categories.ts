import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { AdminCatalogService } from '../../core/services/admin-catalog.service';
import { Category } from '../../core/models/catalog';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-admin-categories',
  imports: [FormsModule],
  templateUrl: './categories.html',
  styleUrls: ['../admin.scss', './categories.scss'],
})
export class Categories implements OnInit {
  private readonly service = inject(AdminCatalogService);

  protected readonly categories = signal<Category[]>([]);
  protected readonly error = signal('');
  protected readonly editingId = signal<number | null>(null);

  protected newName = '';
  protected editName = '';

  ngOnInit(): void {
    this.load();
  }

  add(): void {
    const name = this.newName.trim();
    if (!name) {
      return;
    }
    this.service.createCategory({ name }).subscribe({
      next: () => {
        this.newName = '';
        this.load();
      },
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  startEdit(category: Category): void {
    this.editingId.set(category.id);
    this.editName = category.name;
  }

  saveEdit(category: Category): void {
    const name = this.editName.trim();
    if (!name) {
      return;
    }
    this.service.updateCategory(category.id, { name }).subscribe({
      next: () => {
        this.editingId.set(null);
        this.load();
      },
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  toggle(category: Category): void {
    this.service.updateCategory(category.id, { is_active: !category.is_active }).subscribe({
      next: () => this.load(),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  remove(category: Category): void {
    if (!confirm(`Supprimer la catégorie « ${category.name} » ?`)) {
      return;
    }
    this.service.deleteCategory(category.id).subscribe({
      next: () => this.load(),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  private load(): void {
    this.error.set('');
    this.service.categories().subscribe({
      next: (c) => this.categories.set(c),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }
}
