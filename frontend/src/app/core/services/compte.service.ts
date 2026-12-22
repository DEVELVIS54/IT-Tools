import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { User } from '../models/user';
import { Address, Order } from '../models/shop';
import { Paginated } from '../models/catalog';

/** Compte client : adresses, profil, mot de passe, commandes, checkout. */
@Injectable({ providedIn: 'root' })
export class CompteService {
  private readonly http = inject(HttpClient);
  private readonly api = environment.apiUrl;

  /* ---- Adresses ---- */
  addresses(): Observable<Address[]> {
    return this.http.get<ApiResponse<Address[]>>(`${this.api}/addresses`).pipe(map((r) => r.data));
  }

  createAddress(data: Partial<Address>): Observable<Address> {
    return this.http.post<ApiResponse<Address>>(`${this.api}/addresses`, data).pipe(map((r) => r.data));
  }

  updateAddress(id: number, data: Partial<Address>): Observable<Address> {
    return this.http.put<ApiResponse<Address>>(`${this.api}/addresses/${id}`, data).pipe(map((r) => r.data));
  }

  setDefaultAddress(id: number): Observable<Address> {
    return this.http.patch<ApiResponse<Address>>(`${this.api}/addresses/${id}/default`, {}).pipe(map((r) => r.data));
  }

  deleteAddress(id: number): Observable<void> {
    return this.http.delete<ApiResponse<null>>(`${this.api}/addresses/${id}`).pipe(map(() => undefined));
  }

  /* ---- Profil ---- */
  updateProfile(data: Partial<User> & { current_password?: string }): Observable<User> {
    return this.http.put<ApiResponse<User>>(`${this.api}/profile`, data).pipe(map((r) => r.data));
  }

  updatePassword(current: string, password: string, confirmation: string): Observable<string> {
    return this.http
      .put<ApiResponse<null>>(`${this.api}/profile/password`, {
        current_password: current,
        password,
        password_confirmation: confirmation,
      })
      .pipe(map((r) => r.message ?? ''));
  }

  /* ---- Commandes ---- */
  orders(page = 1): Observable<Paginated<Order>> {
    return this.http
      .get<ApiResponse<Paginated<Order>>>(`${this.api}/orders`, { params: { page } })
      .pipe(map((r) => r.data));
  }

  order(id: number): Observable<Order> {
    return this.http.get<ApiResponse<Order>>(`${this.api}/orders/${id}`).pipe(map((r) => r.data));
  }

  checkPromo(code: string): Observable<{ code: string; discount: number }> {
    return this.http
      .post<ApiResponse<{ code: string; discount: number }>>(`${this.api}/cart/promo`, { code })
      .pipe(map((r) => r.data));
  }

  checkout(payload: {
    address_id?: number;
    address?: Partial<Address>;
    promo_code?: string;
    save_address?: boolean;
  }): Observable<Order> {
    const key = uuidV4();
    return this.http
      .post<ApiResponse<Order>>(`${this.api}/orders`, payload, { headers: { 'Idempotency-Key': key } })
      .pipe(map((r) => r.data));
  }
}

/** UUID v4 (clé d'idempotence) : randomUUID si disponible, sinon généré avec getRandomValues. */
function uuidV4(): string {
  if (typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  const b = crypto.getRandomValues(new Uint8Array(16));
  b[6] = (b[6] & 0x0f) | 0x40; // version 4
  b[8] = (b[8] & 0x3f) | 0x80; // variante RFC 4122
  const h = Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}
