import { Component, inject, input, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CompteService } from '../../core/services/compte.service';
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
  protected readonly fcfa = formatFcfa;

  protected readonly order = signal<Order | null>(null);

  ngOnInit(): void {
    const id = Number(this.id());
    if (id) {
      this.compte.order(id).subscribe({ next: (o) => this.order.set(o) });
    }
  }
}
