import { Component, inject, OnInit, signal } from '@angular/core';
import { FormArray, FormGroup, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { forkJoin } from 'rxjs';
import { AdminCatalogService } from '../../core/services/admin-catalog.service';
import { Brand, Category, Product, ProductFormData, ProductImage } from '../../core/models/catalog';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-produit-form',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './produit-form.html',
  styleUrls: ['../admin.scss', './produit-form.scss'],
})
export class ProduitForm implements OnInit {
  private readonly fb = inject(NonNullableFormBuilder);
  private readonly service = inject(AdminCatalogService);
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);

  protected readonly categories = signal<Category[]>([]);
  protected readonly brands = signal<Brand[]>([]);
  protected readonly images = signal<ProductImage[]>([]);
  protected readonly productId = signal<number | null>(null);
  protected readonly saving = signal(false);
  protected readonly uploading = signal(false);
  protected readonly error = signal('');
  protected readonly success = signal('');
  protected readonly fieldErrors = signal<Record<string, string>>({});

  protected readonly form = this.fb.group({
    name: ['', [Validators.required, Validators.maxLength(200)]],
    sku: ['', [Validators.required, Validators.maxLength(60)]],
    category_id: [null as number | null, Validators.required],
    brand_id: [null as number | null, Validators.required],
    short_description: [''],
    description: [''],
    price: [0, [Validators.required, Validators.min(0)]],
    compare_at_price: [null as number | null],
    stock: [0, [Validators.required, Validators.min(0)]],
    low_stock_threshold: [5, [Validators.min(0)]],
    is_featured: [false],
    is_active: [true],
    specs: this.fb.array<FormGroup>([]),
  });

  get specs(): FormArray<FormGroup> {
    return this.form.get('specs') as FormArray<FormGroup>;
  }

  get isEdit(): boolean {
    return this.productId() !== null;
  }

  ngOnInit(): void {
    forkJoin({ categories: this.service.categories(), brands: this.service.brands() }).subscribe({
      next: ({ categories, brands }) => {
        this.categories.set(categories);
        this.brands.set(brands);
      },
      error: (err) => this.error.set(extractApiError(err).message),
    });

    const id = this.route.snapshot.paramMap.get('id');
    if (id && id !== 'nouveau') {
      this.productId.set(Number(id));
      this.service.product(Number(id)).subscribe({
        next: (p) => this.fill(p),
        error: (err) => this.error.set(extractApiError(err).message),
      });
    } else {
      this.addSpec();
    }
  }

  addSpec(key = '', value = ''): void {
    this.specs.push(this.fb.group({ key: [key], value: [value] }));
  }

  removeSpec(index: number): void {
    this.specs.removeAt(index);
  }

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.saving.set(true);
    this.error.set('');
    this.success.set('');
    this.fieldErrors.set({});

    const data = this.toPayload();
    const request = this.isEdit
      ? this.service.updateProduct(this.productId()!, data)
      : this.service.createProduct(data);

    request.subscribe({
      next: (product) => {
        this.saving.set(false);
        if (!this.isEdit) {
          this.productId.set(product.id);
          this.images.set(product.images);
          this.success.set('Produit créé. Vous pouvez maintenant ajouter des photos.');
          void this.router.navigate(['/admin/produits', product.id], { replaceUrl: true });
        } else {
          this.success.set('Modifications enregistrées.');
        }
      },
      error: (err) => {
        this.saving.set(false);
        const { message, fields } = extractApiError(err);
        this.error.set(message);
        this.fieldErrors.set(fields);
      },
    });
  }

  /* ---- Photos ---- */
  onFileSelected(event: Event): void {
    const input = event.target as HTMLInputElement;
    if (input.files?.length) {
      this.upload(Array.from(input.files));
      input.value = '';
    }
  }

  onDrop(event: DragEvent): void {
    event.preventDefault();
    if (event.dataTransfer?.files.length) {
      this.upload(Array.from(event.dataTransfer.files));
    }
  }

  deleteImage(image: ProductImage): void {
    if (!this.productId() || !confirm('Supprimer cette photo ?')) {
      return;
    }
    this.service.deleteImage(this.productId()!, image.id).subscribe({
      next: () => this.images.update((list) => list.filter((i) => i.id !== image.id)),
      error: (err) => this.error.set(extractApiError(err).message),
    });
  }

  private upload(files: File[]): void {
    const id = this.productId();
    if (!id) {
      this.error.set("Enregistrez d'abord le produit avant d'ajouter des photos.");
      return;
    }
    this.uploading.set(true);
    this.error.set('');
    let remaining = files.length;
    for (const file of files) {
      this.service.uploadImage(id, file).subscribe({
        next: (image) => {
          this.images.update((list) => [...list, image]);
          if (--remaining === 0) {
            this.uploading.set(false);
          }
        },
        error: (err) => {
          this.error.set(extractApiError(err).message);
          this.uploading.set(false);
        },
      });
    }
  }

  private fill(p: Product): void {
    this.images.set(p.images);
    this.specs.clear();
    for (const [key, value] of Object.entries(p.specs ?? {})) {
      this.addSpec(key, value);
    }
    if (this.specs.length === 0) {
      this.addSpec();
    }
    this.form.patchValue({
      name: p.name,
      sku: p.sku,
      category_id: p.category?.id ?? null,
      brand_id: p.brand?.id ?? null,
      short_description: p.short_description ?? '',
      description: p.description ?? '',
      price: p.price,
      compare_at_price: p.compare_at_price,
      stock: p.stock,
      low_stock_threshold: p.low_stock ? p.stock : 5,
      is_featured: p.is_featured,
      is_active: p.is_active,
    });
  }

  private toPayload(): ProductFormData {
    const raw = this.form.getRawValue();
    const specs: Record<string, string> = {};
    for (const group of raw.specs) {
      const key = String(group['key'] ?? '').trim();
      const value = String(group['value'] ?? '').trim();
      if (key && value) {
        specs[key] = value;
      }
    }
    return {
      name: raw.name,
      sku: raw.sku,
      category_id: raw.category_id,
      brand_id: raw.brand_id,
      short_description: raw.short_description || null,
      description: raw.description || null,
      price: Number(raw.price),
      compare_at_price: raw.compare_at_price ? Number(raw.compare_at_price) : null,
      stock: Number(raw.stock),
      low_stock_threshold: Number(raw.low_stock_threshold),
      specs,
      is_featured: raw.is_featured,
      is_active: raw.is_active,
    };
  }
}
