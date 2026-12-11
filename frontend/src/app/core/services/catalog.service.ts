import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { Brand, Category, Paginated, Product, ProductListItem } from '../models/catalog';

/** Catalogue public (lecture seule). */
@Injectable({ providedIn: 'root' })
export class CatalogService {
  private readonly http = inject(HttpClient);
  private readonly api = environment.apiUrl;

  categories(): Observable<Category[]> {
    return this.http.get<ApiResponse<Category[]>>(`${this.api}/categories`).pipe(map((r) => r.data));
  }

  brands(): Observable<Brand[]> {
    return this.http.get<ApiResponse<Brand[]>>(`${this.api}/brands`).pipe(map((r) => r.data));
  }

  products(filters: Record<string, string | number | boolean | undefined> = {}): Observable<Paginated<ProductListItem>> {
    let params = new HttpParams();
    for (const [key, value] of Object.entries(filters)) {
      if (value !== undefined && value !== '' && value !== false) {
        params = params.set(key, String(value));
      }
    }
    return this.http
      .get<ApiResponse<Paginated<ProductListItem>>>(`${this.api}/products`, { params })
      .pipe(map((r) => r.data));
  }

  product(slug: string): Observable<Product> {
    return this.http.get<ApiResponse<Product>>(`${this.api}/products/${slug}`).pipe(map((r) => r.data));
  }
}
