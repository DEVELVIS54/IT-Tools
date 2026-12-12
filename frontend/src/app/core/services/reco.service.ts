import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { ProductListItem } from '../models/catalog';

export interface SearchSuggestions {
  products: { slug: string; name: string }[];
  categories: { slug: string; name: string }[];
}

export interface TrackPayload {
  type: 'view_product' | 'view_category' | 'search' | 'add_to_cart';
  product_id?: number;
  category_id?: number;
  query?: string;
}

/** Recommandations et suivi de navigation. */
@Injectable({ providedIn: 'root' })
export class RecoService {
  private readonly http = inject(HttpClient);
  private readonly api = environment.apiUrl;

  related(slug: string): Observable<ProductListItem[]> {
    return this.http
      .get<ApiResponse<ProductListItem[]>>(`${this.api}/products/${slug}/related`)
      .pipe(map((r) => r.data));
  }

  forYou(): Observable<ProductListItem[]> {
    return this.http.get<ApiResponse<ProductListItem[]>>(`${this.api}/recommendations`).pipe(map((r) => r.data));
  }

  suggestions(q: string): Observable<SearchSuggestions> {
    return this.http
      .get<ApiResponse<SearchSuggestions>>(`${this.api}/search/suggestions`, { params: { q } })
      .pipe(map((r) => r.data));
  }

  /** Enregistre un événement de navigation (sans bloquer l'interface). */
  track(payload: TrackPayload): void {
    this.http.post(`${this.api}/events`, payload).subscribe({ error: () => {} });
  }
}
