import { Component, inject, OnInit, signal } from '@angular/core';
import { DatePipe } from '@angular/common';
import { CompteService } from '../../core/services/compte.service';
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
  protected readonly fcfa = formatFcfa;

  protected readonly orders = signal<Order[]>([]);
  protected readonly ouverte = signal<number | null>(null);
  protected readonly loading = signal(true);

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
}
