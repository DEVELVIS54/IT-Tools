import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { AdminService } from '../../core/services/admin.service';
import { Customer, CustomerDetail } from '../../core/models/admin';
import { Paginated } from '../../core/models/catalog';
import { formatFcfa } from '../../shared/utils/format';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-clients',
  imports: [FormsModule],
  templateUrl: './clients.html',
  styleUrls: ['../admin.scss', './clients.scss'],
})
export class Clients implements OnInit {
  private readonly admin = inject(AdminService);
  protected readonly fcfa = formatFcfa;

  protected readonly page = signal<Paginated<Customer> | null>(null);
  protected readonly detail = signal<CustomerDetail | null>(null);
  protected readonly error = signal('');

  protected recherche = '';
  protected bloques = '';
  private currentPage = 1;

  ngOnInit(): void {
    this.charger();
  }

  charger(): void {
    this.admin.customers({ q: this.recherche, blocked: this.bloques, page: this.currentPage }).subscribe({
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
    this.admin.customer(id).subscribe({ next: (c) => this.detail.set(c) });
  }

  fermer(): void {
    this.detail.set(null);
  }

  basculerBlocage(c: Customer | CustomerDetail): void {
    const nom = c.full_name;
    if (!confirm(`${c.is_blocked ? 'Débloquer' : 'Bloquer'} ${nom} ?`)) {
      return;
    }
    this.admin.toggleBlock(c.id).subscribe({
      next: () => {
        this.charger();
        if (this.detail()?.id === c.id) {
          this.ouvrir(c.id);
        }
      },
      error: (e) => this.error.set(extractApiError(e).message),
    });
  }

  statutClasse(status: string): string {
    return status;
  }
}
