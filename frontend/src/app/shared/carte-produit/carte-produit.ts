import { Component, inject, input, output } from '@angular/core';
import { RouterLink } from '@angular/router';
import { ProductListItem } from '../../core/models/catalog';
import { AuthService } from '../../core/services/auth.service';
import { FavorisService } from '../../core/services/favoris.service';
import { formatFcfa } from '../utils/format';

@Component({
  selector: 'app-carte-produit',
  imports: [RouterLink],
  templateUrl: './carte-produit.html',
  styleUrl: './carte-produit.scss',
})
export class CarteProduit {
  readonly produit = input.required<ProductListItem>();
  readonly ajouter = output<ProductListItem>();

  protected readonly auth = inject(AuthService);
  protected readonly favoris = inject(FavorisService);
  protected readonly fcfa = formatFcfa;

  toggleFavori(event: Event): void {
    event.preventDefault();
    event.stopPropagation();
    this.favoris.toggle(this.produit().id).subscribe();
  }
}
