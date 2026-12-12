import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { Paginated } from '../models/catalog';
import { Order } from '../models/shop';
import { AdminOrderRow, Customer, CustomerDetail, DashboardData, PaymentRow } from '../models/admin';

/** Espace administrateur : tableau de bord, commandes, clients, paiements. */
@Injectable({ providedIn: 'root' })
export class AdminService {
  private readonly http = inject(HttpClient);
  private readonly api = `${environment.apiUrl}/admin`;

  private params(obj: Record<string, string | number>): HttpParams {
    let p = new HttpParams();
    for (const [k, v] of Object.entries(obj)) {
      if (v !== undefined && v !== '') {
        p = p.set(k, String(v));
      }
    }
    return p;
  }

  dashboard(): Observable<DashboardData> {
    return this.http.get<ApiResponse<DashboardData>>(`${this.api}/dashboard`).pipe(map((r) => r.data));
  }

  orders(filters: Record<string, string | number> = {}): Observable<Paginated<AdminOrderRow>> {
    return this.http
      .get<ApiResponse<Paginated<AdminOrderRow>>>(`${this.api}/orders`, { params: this.params(filters) })
      .pipe(map((r) => r.data));
  }

  order(id: number): Observable<Order> {
    return this.http.get<ApiResponse<Order>>(`${this.api}/orders/${id}`).pipe(map((r) => r.data));
  }

  updateOrderStatus(id: number, status: string, reason?: string): Observable<Order> {
    return this.http
      .patch<ApiResponse<Order>>(`${this.api}/orders/${id}/status`, { status, reason })
      .pipe(map((r) => r.data));
  }

  customers(filters: Record<string, string | number> = {}): Observable<Paginated<Customer>> {
    return this.http
      .get<ApiResponse<Paginated<Customer>>>(`${this.api}/customers`, { params: this.params(filters) })
      .pipe(map((r) => r.data));
  }

  customer(id: number): Observable<CustomerDetail> {
    return this.http.get<ApiResponse<CustomerDetail>>(`${this.api}/customers/${id}`).pipe(map((r) => r.data));
  }

  toggleBlock(id: number): Observable<{ id: number; is_blocked: boolean }> {
    return this.http
      .patch<ApiResponse<{ id: number; is_blocked: boolean }>>(`${this.api}/customers/${id}/block`, {})
      .pipe(map((r) => r.data));
  }

  payments(filters: Record<string, string | number> = {}): Observable<Paginated<PaymentRow>> {
    return this.http
      .get<ApiResponse<Paginated<PaymentRow>>>(`${this.api}/payments`, { params: this.params(filters) })
      .pipe(map((r) => r.data));
  }
}
