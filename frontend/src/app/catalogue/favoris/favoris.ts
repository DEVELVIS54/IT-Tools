import { Component, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { HttpClient } from '@angular/common/http';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../../core/models/api';
import { ProductListItem } from '../../core/models/catalog';
import { CarteProduit } from '../../shared/carte-produit/carte-produit';
import { CartService } from '../../core/services/cart.service';
import { FavorisService } from '../../core/services/favoris.service';

@Component({
  selector: 'app-favoris',
  imports: [RouterLink, CarteProduit],
  templateUrl: './favoris.html',
  styleUrl: './favoris.scss',
})
export class Favoris implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly cart = inject(CartService);
  private readonly favoris = inject(FavorisService);

  protected readonly produits = signal<ProductListItem[]>([]);
  protected readonly loading = signal(true);

  ngOnInit(): void {
    this.charger();
  }

  charger(): void {
    this.loading.set(true);
    this.http.get<ApiResponse<ProductListItem[]>>(`${environment.apiUrl}/favorites`).subscribe({
      next: (res) => {
        this.produits.set(res.data);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  ajouterAuPanier(produit: ProductListItem): void {
    this.cart.add(produit.id).subscribe();
  }
}
