import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { DatePipe } from '@angular/common';
import { AdminService } from '../../core/services/admin.service';
import { AdminOrderRow } from '../../core/models/admin';
import { Order } from '../../core/models/shop';
import { Paginated } from '../../core/models/catalog';
import { formatFcfa } from '../../shared/utils/format';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-commandes-admin',
  imports: [FormsModule, DatePipe],
  templateUrl: './commandes-admin.html',
  styleUrls: ['../admin.scss', './commandes-admin.scss'],
})
export class CommandesAdmin implements OnInit {
  private readonly admin = inject(AdminService);
  protected readonly fcfa = formatFcfa;

  protected readonly page = signal<Paginated<AdminOrderRow> | null>(null);
  protected readonly detail = signal<Order | null>(null);
  protected readonly error = signal('');

  protected statut = '';
  protected recherche = '';
  private currentPage = 1;

  // Transitions autorisées depuis chaque statut
  private readonly transitions: Record<string, { value: string; label: string }[]> = {
    en_attente: [{ value: 'annulee', label: 'Annuler' }],
    payee: [
      { value: 'expediee', label: 'Marquer expédiée' },
      { value: 'annulee', label: 'Annuler' },
    ],
    expediee: [{ value: 'livree', label: 'Marquer livrée' }],
    livree: [],
    annulee: [],
  };

  ngOnInit(): void {
    this.charger();
  }

  charger(): void {
    this.admin.orders({ status: this.statut, q: this.recherche, page: this.currentPage }).subscribe({
      next: (p) => this.page.set(p),
      error: (e) => this.error.set(extractApiError(e).message),
    });
  }

  filtrer(): void {
    this.currentPage = 1;
    this.charger();
  }

  goTo(p: number): void {
    this.currentPage = p;
    this.charger();
  }

  ouvrir(id: number): void {
    this.admin.order(id).subscribe({ next: (o) => this.detail.set(o) });
  }

  fermer(): void {
    this.detail.set(null);
  }

  actions(status: string): { value: string; label: string }[] {
    return this.transitions[status] ?? [];
  }

  changerStatut(order: Order, status: string): void {
    let reason: string | undefined;
    if (status === 'annulee') {
      reason = prompt("Motif de l'annulation (facultatif) :") ?? undefined;
    }
    this.admin.updateOrderStatus(order.id, status, reason).subscribe({
      next: (o) => {
        this.detail.set(o);
        this.charger();
      },
      error: (e) => this.error.set(extractApiError(e).message),
    });
  }

  statutClasse(status: string): string {
    return status;
  }
}
