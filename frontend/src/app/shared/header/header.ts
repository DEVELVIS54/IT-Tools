import { Component, inject, signal } from '@angular/core';
import { Subject } from 'rxjs';
import { debounceTime, switchMap } from 'rxjs/operators';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink, RouterLinkActive } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { FavorisService } from '../../core/services/favoris.service';
import { CartService } from '../../core/services/cart.service';
import { RecoService, SearchSuggestions } from '../../core/services/reco.service';
import { CatalogService } from '../../core/services/catalog.service';
import { Category } from '../../core/models/catalog';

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
  private readonly reco = inject(RecoService);
  private readonly router = inject(Router);
  private readonly catalog = inject(CatalogService);

  protected recherche = '';
  protected readonly menuOuvert = signal(false);
  protected readonly compteOuvert = signal(false);
  protected readonly categoriesOuvertes = signal(false);
  protected readonly categories = signal<Category[]>([]);
  protected readonly suggestions = signal<SearchSuggestions | null>(null);
  protected readonly suggestionsOuvertes = signal(false);
  private readonly saisie$ = new Subject<string>();

  constructor() {
    this.catalog.categories().subscribe({ next: (c) => this.categories.set(c), error: () => {} });
    this.saisie$
      .pipe(debounceTime(200), switchMap((q) => this.reco.suggestions(q)))
      .subscribe({ next: (s) => this.suggestions.set(s) });
  }

  onSaisie(): void {
    const q = this.recherche.trim();
    this.suggestionsOuvertes.set(q.length >= 2);
    if (q.length >= 2) {
      this.saisie$.next(q);
    } else {
      this.suggestions.set(null);
    }
  }

  fermerSuggestions(): void {
    setTimeout(() => this.suggestionsOuvertes.set(false), 150);
  }

  chercher(): void {
    const q = this.recherche.trim();
    if (q) {
      this.reco.track({ type: 'search', query: q });
    }
    this.suggestionsOuvertes.set(false);
    this.router.navigate(['/catalogue'], { queryParams: q ? { q } : {} });
    this.menuOuvert.set(false);
  }

  /** Ferme menus, panneau mobile et suggestions (navigation ou touche Échap). */
  fermerTout(): void {
    this.menuOuvert.set(false);
    this.compteOuvert.set(false);
    this.categoriesOuvertes.set(false);
    this.suggestionsOuvertes.set(false);
  }

  logout(): void {
    this.fermerTout();
    this.auth.logout().subscribe({
      complete: () => {
        this.favoris.reset();
        void this.router.navigate(['/']);
      },
      error: () => void this.router.navigate(['/']),
    });
  }
}
