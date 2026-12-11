import { HttpClient } from '@angular/common/http';
import { computed, inject, Injectable, signal } from '@angular/core';
import { Observable } from 'rxjs';
import { map, tap } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { Cart } from '../models/shop';

/** Panier : état partagé (compteur dans l'en-tête, page panier, tunnel). */
@Injectable({ providedIn: 'root' })
export class CartService {
  private readonly http = inject(HttpClient);
  private readonly api = `${environment.apiUrl}/cart`;

  private readonly cartSig = signal<Cart | null>(null);

  readonly cart = this.cartSig.asReadonly();
  readonly count = computed(() => this.cartSig()?.count ?? 0);
  readonly subtotal = computed(() => this.cartSig()?.subtotal ?? 0);

  load(): void {
    this.http.get<ApiResponse<Cart>>(this.api).subscribe({
      next: (res) => this.cartSig.set(res.data),
      error: () => {},
    });
  }

  add(productId: number, quantity = 1): Observable<Cart> {
    return this.http
      .post<ApiResponse<Cart>>(`${this.api}/items`, { product_id: productId, quantity })
      .pipe(map((r) => r.data), tap((c) => this.cartSig.set(c)));
  }

  updateQty(productId: number, quantity: number): Observable<Cart> {
    return this.http
      .put<ApiResponse<Cart>>(`${this.api}/items/${productId}`, { quantity })
      .pipe(map((r) => r.data), tap((c) => this.cartSig.set(c)));
  }

  remove(productId: number): Observable<Cart> {
    return this.http
      .delete<ApiResponse<Cart>>(`${this.api}/items/${productId}`)
      .pipe(map((r) => r.data), tap((c) => this.cartSig.set(c)));
  }

  clear(): Observable<Cart> {
    return this.http.delete<ApiResponse<Cart>>(this.api).pipe(map((r) => r.data), tap((c) => this.cartSig.set(c)));
  }
}
