import { Component, inject, OnInit, signal } from '@angular/core';
import { DatePipe } from '@angular/common';
import { CompteService } from '../../core/services/compte.service';
import { PaiementService } from '../../core/services/paiement.service';
import { Order } from '../../core/models/shop';
import { formatFcfa } from '../../shared/utils/format';

@Component({
  selector: 'app-commandes',
  imports: [DatePipe],
  templateUrl: './commandes.html',
  styleUrl: './commandes.scss',
})
export class Commandes implements OnInit {
  private readonly compte = inject(CompteService);
  private readonly paiement = inject(PaiementService);
  protected readonly fcfa = formatFcfa;

  protected readonly orders = signal<Order[]>([]);
  protected readonly ouverte = signal<number | null>(null);
  protected readonly loading = signal(true);
  protected readonly paiementId = signal<number | null>(null);

  ngOnInit(): void {
    this.compte.orders().subscribe({
      next: (p) => {
        this.orders.set(p.items);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  basculer(order: Order): void {
    if (this.ouverte() === order.id) {
      this.ouverte.set(null);
      return;
    }
    if (order.items) {
      this.ouverte.set(order.id);
      return;
    }
    this.compte.order(order.id).subscribe({
      next: (full) => {
        this.orders.update((list) => list.map((o) => (o.id === full.id ? full : o)));
        this.ouverte.set(full.id);
      },
    });
  }

  classeStatut(status: string): string {
    return status;
  }

  payer(order: Order, event: Event): void {
    event.stopPropagation();
    this.paiementId.set(order.id);
    this.paiement.pay(order.id).subscribe({
      next: (init) => (window.location.href = init.payment_url),
      error: () => this.paiementId.set(null),
    });
  }
}
