import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink, RouterLinkActive } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { FavorisService } from '../../core/services/favoris.service';
import { CartService } from '../../core/services/cart.service';

@Component({
  selector: 'app-header',
  imports: [RouterLink, RouterLinkActive, FormsModule],
  templateUrl: './header.html',
  styleUrl: './header.scss',
})
export class Header {
  protected readonly auth = inject(AuthService);
  protected readonly favoris = inject(FavorisService);
  protected readonly cart = inject(CartService);
  private readonly router = inject(Router);

  protected recherche = '';
  protected readonly menuOuvert = signal(false);

  chercher(): void {
    const q = this.recherche.trim();
    this.router.navigate(['/catalogue'], { queryParams: q ? { q } : {} });
    this.menuOuvert.set(false);
  }

  logout(): void {
    this.auth.logout().subscribe({
      complete: () => {
        this.favoris.reset();
        void this.router.navigate(['/']);
      },
      error: () => void this.router.navigate(['/']),
    });
  }
}
