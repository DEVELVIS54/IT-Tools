import { Component, inject, OnDestroy, OnInit, signal } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { PaiementService } from '../../core/services/paiement.service';

@Component({
  selector: 'app-paiement-retour',
  imports: [RouterLink],
  templateUrl: './paiement-retour.html',
  styleUrl: './paiement-retour.scss',
})
export class PaiementRetour implements OnInit, OnDestroy {
  private readonly route = inject(ActivatedRoute);
  private readonly paiement = inject(PaiementService);

  protected readonly etat = signal<'verification' | 'payee' | 'attente' | 'refusee'>('verification');
  private orderId = 0;
  private essais = 0;
  private timer?: ReturnType<typeof setTimeout>;

  ngOnInit(): void {
    // parseInt et non Number : FedaPay ajoute ?id=…&status=… au lien de retour,
    // ce qui peut donner « order=12?id=345 ».
    this.orderId = parseInt(this.route.snapshot.queryParamMap.get('order') ?? '', 10) || 0;
    if (this.orderId) {
      this.verifier();
    }
  }

  ngOnDestroy(): void {
    clearTimeout(this.timer);
  }

  private verifier(): void {
    this.paiement.status(this.orderId).subscribe({
      next: (s) => {
        if (s.order_status === 'payee') {
          this.etat.set('payee');
        } else if (s.payment_status === 'declined' || s.payment_status === 'canceled') {
          this.etat.set('refusee');
        } else if (this.essais < 5) {
          this.essais++;
          this.timer = setTimeout(() => this.verifier(), 1500);
        } else {
          this.etat.set('attente');
        }
      },
      error: () => this.etat.set('attente'),
    });
  }
}
