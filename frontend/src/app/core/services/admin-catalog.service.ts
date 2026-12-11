import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import {
  Brand,
  Category,
  Paginated,
  Product,
  ProductFormData,
  ProductImage,
  ProductListItem,
} from '../models/catalog';

/** Gestion du catalogue côté administrateur (CRUD). */
@Injectable({ providedIn: 'root' })
export class AdminCatalogService {
  private readonly http = inject(HttpClient);
  private readonly api = `${environment.apiUrl}/admin`;

  /* ---- Produits ---- */
  products(params: Record<string, string | number> = {}): Observable<Paginated<ProductListItem>> {
    let httpParams = new HttpParams();
    for (const [k, v] of Object.entries(params)) {
      if (v !== undefined && v !== '') {
        httpParams = httpParams.set(k, String(v));
      }
    }
    return this.http
      .get<ApiResponse<Paginated<ProductListItem>>>(`${this.api}/products`, { params: httpParams })
      .pipe(map((r) => r.data));
  }

  product(id: number): Observable<Product> {
    return this.http.get<ApiResponse<Product>>(`${this.api}/products/${id}`).pipe(map((r) => r.data));
  }

  createProduct(data: ProductFormData): Observable<Product> {
    return this.http.post<ApiResponse<Product>>(`${this.api}/products`, data).pipe(map((r) => r.data));
  }

  updateProduct(id: number, data: Partial<ProductFormData>): Observable<Product> {
    return this.http.put<ApiResponse<Product>>(`${this.api}/products/${id}`, data).pipe(map((r) => r.data));
  }

  updateStock(id: number, stock: number, threshold: number): Observable<Product> {
    return this.http
      .patch<ApiResponse<Product>>(`${this.api}/products/${id}/stock`, { stock, low_stock_threshold: threshold })
      .pipe(map((r) => r.data));
  }

  deleteProduct(id: number): Observable<void> {
    return this.http.delete<ApiResponse<null>>(`${this.api}/products/${id}`).pipe(map(() => undefined));
  }

  restoreProduct(id: number): Observable<Product> {
    return this.http.post<ApiResponse<Product>>(`${this.api}/products/${id}/restore`, {}).pipe(map((r) => r.data));
  }

  /* ---- Photos ---- */
  uploadImage(productId: number, file: File, alt?: string): Observable<ProductImage> {
    const form = new FormData();
    form.append('image', file);
    if (alt) {
      form.append('alt', alt);
    }
    return this.http
      .post<ApiResponse<ProductImage>>(`${this.api}/products/${productId}/images`, form)
      .pipe(map((r) => r.data));
  }

  deleteImage(productId: number, imageId: number): Observable<void> {
    return this.http
      .delete<ApiResponse<null>>(`${this.api}/products/${productId}/images/${imageId}`)
      .pipe(map(() => undefined));
  }

  reorderImages(productId: number, order: number[]): Observable<ProductImage[]> {
    return this.http
      .put<ApiResponse<ProductImage[]>>(`${this.api}/products/${productId}/images/reorder`, { order })
      .pipe(map((r) => r.data));
  }

  /* ---- Catégories ---- */
  categories(): Observable<Category[]> {
    return this.http.get<ApiResponse<Category[]>>(`${this.api}/categories`).pipe(map((r) => r.data));
  }

  createCategory(data: Partial<Category>): Observable<Category> {
    return this.http.post<ApiResponse<Category>>(`${this.api}/categories`, data).pipe(map((r) => r.data));
  }

  updateCategory(id: number, data: Partial<Category>): Observable<Category> {
    return this.http.put<ApiResponse<Category>>(`${this.api}/categories/${id}`, data).pipe(map((r) => r.data));
  }

  deleteCategory(id: number): Observable<void> {
    return this.http.delete<ApiResponse<null>>(`${this.api}/categories/${id}`).pipe(map(() => undefined));
  }

  /* ---- Marques ---- */
  brands(): Observable<Brand[]> {
    return this.http.get<ApiResponse<Brand[]>>(`${this.api}/brands`).pipe(map((r) => r.data));
  }

  createBrand(data: Partial<Brand>): Observable<Brand> {
    return this.http.post<ApiResponse<Brand>>(`${this.api}/brands`, data).pipe(map((r) => r.data));
  }
}
