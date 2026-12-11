import { Component, inject, input, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CompteService } from '../../core/services/compte.service';
import { PaiementService } from '../../core/services/paiement.service';
import { Order } from '../../core/models/shop';
import { formatFcfa } from '../../shared/utils/format';

@Component({
  selector: 'app-confirmation',
  imports: [RouterLink],
  templateUrl: './confirmation.html',
  styleUrl: './confirmation.scss',
})
export class Confirmation implements OnInit {
  readonly id = input<string>('');
  private readonly compte = inject(CompteService);
  private readonly paiement = inject(PaiementService);
  protected readonly fcfa = formatFcfa;

  protected readonly order = signal<Order | null>(null);
  protected readonly paiementEnCours = signal(false);

  ngOnInit(): void {
    const id = Number(this.id());
    if (id) {
      this.compte.order(id).subscribe({ next: (o) => this.order.set(o) });
    }
  }

  payer(): void {
    const o = this.order();
    if (!o) {
      return;
    }
    this.paiementEnCours.set(true);
    this.paiement.pay(o.id).subscribe({
      next: (init) => (window.location.href = init.payment_url),
      error: () => this.paiementEnCours.set(false),
    });
  }
}
