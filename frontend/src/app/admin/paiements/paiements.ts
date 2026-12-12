import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { DatePipe } from '@angular/common';
import { AdminService } from '../../core/services/admin.service';
import { PaymentRow } from '../../core/models/admin';
import { Paginated } from '../../core/models/catalog';
import { formatFcfa } from '../../shared/utils/format';

@Component({
  selector: 'app-paiements',
  imports: [FormsModule, DatePipe],
  templateUrl: './paiements.html',
  styleUrls: ['../admin.scss', './paiements.scss'],
})
export class Paiements implements OnInit {
  private readonly admin = inject(AdminService);
  protected readonly fcfa = formatFcfa;

  protected readonly page = signal<Paginated<PaymentRow> | null>(null);
  protected statut = '';
  private currentPage = 1;

  ngOnInit(): void {
    this.charger();
  }

  charger(): void {
    this.admin.payments({ status: this.statut, page: this.currentPage }).subscribe({ next: (p) => this.page.set(p) });
  }

  filtrer(): void {
    this.currentPage = 1;
    this.charger();
  }

  goTo(p: number): void {
    this.currentPage = p;
    this.charger();
  }
}
