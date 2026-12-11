import { Component, inject, OnInit, signal } from '@angular/core';
import { ActivatedRoute, Router } from '@angular/router';
import { PaiementService } from '../../core/services/paiement.service';
import { formatFcfa } from '../../shared/utils/format';
import { CompteService } from '../../core/services/compte.service';
import { Order } from '../../core/models/shop';

/**
 * Page de simulation du paiement (driver « fake »), remplacée par la vraie
 * page FedaPay lorsque les clés sont configurées.
 */
@Component({
  selector: 'app-paiement-simulation',
  templateUrl: './paiement-simulation.html',
  styleUrl: './paiement-simulation.scss',
})
export class PaiementSimulation implements OnInit {
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly paiement = inject(PaiementService);
  private readonly compte = inject(CompteService);
  protected readonly fcfa = formatFcfa;

  protected readonly order = signal<Order | null>(null);
  protected readonly tx = signal('');
  protected readonly traitement = signal(false);

  ngOnInit(): void {
    const p = this.route.snapshot.queryParamMap;
    this.tx.set(p.get('tx') ?? '');
    const orderId = Number(p.get('order'));
    if (orderId) {
      this.compte.order(orderId).subscribe({ next: (o) => this.order.set(o) });
    }
  }

  regler(status: 'approved' | 'declined'): void {
    const o = this.order();
    if (!o || !this.tx()) {
      return;
    }
    this.traitement.set(true);
    this.paiement.simulate(this.tx(), status).subscribe({
      next: () => this.router.navigate(['/paiement/retour'], { queryParams: { order: o.id } }),
      error: () => this.router.navigate(['/paiement/retour'], { queryParams: { order: o.id } }),
    });
  }
}
