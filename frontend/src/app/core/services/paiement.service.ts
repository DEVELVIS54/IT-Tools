import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';

export interface PaymentInit {
  transaction_id: string;
  payment_url: string;
}

export interface PaymentStatus {
  order_status: string;
  payment_status: string | null;
}

/** Paiement : initialisation, statut, et simulation locale du webhook (driver fake). */
@Injectable({ providedIn: 'root' })
export class PaiementService {
  private readonly http = inject(HttpClient);
  private readonly api = environment.apiUrl;

  pay(orderId: number): Observable<PaymentInit> {
    return this.http
      .post<ApiResponse<PaymentInit>>(`${this.api}/orders/${orderId}/pay`, {})
      .pipe(map((r) => r.data));
  }

  status(orderId: number): Observable<PaymentStatus> {
    return this.http
      .get<ApiResponse<PaymentStatus>>(`${this.api}/orders/${orderId}/payment-status`)
      .pipe(map((r) => r.data));
  }

  /**
   * Simulation locale : joue le rôle de FedaPay en appelant le webhook.
   * À utiliser uniquement avec le driver « fake » (pas de vrai paiement).
   */
  simulate(transactionId: string, status: 'approved' | 'declined'): Observable<void> {
    return this.http
      .post<unknown>(`${this.api}/webhooks/fedapay`, { transaction_id: transactionId, status })
      .pipe(map(() => undefined));
  }
}
