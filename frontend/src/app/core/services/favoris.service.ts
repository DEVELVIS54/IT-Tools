import { HttpClient } from '@angular/common/http';
import { computed, inject, Injectable, signal } from '@angular/core';
import { Observable, of } from 'rxjs';
import { map, tap } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { AuthService } from './auth.service';

/**
 * Favoris : garde en mémoire l'ensemble des identifiants favoris du client
 * connecté, pour afficher l'état des cœurs dans toutes les listes.
 */
@Injectable({ providedIn: 'root' })
export class FavorisService {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(AuthService);
  private readonly api = `${environment.apiUrl}/favorites`;

  private readonly idsSet = signal<Set<number>>(new Set());
  private loaded = false;

  readonly count = computed(() => this.idsSet().size);

  /** Charge les identifiants une fois, si le client est connecté. */
  ensureLoaded(): void {
    if (this.loaded || !this.auth.isLoggedIn()) {
      return;
    }
    this.loaded = true;
    this.http.get<ApiResponse<number[]>>(`${this.api}/ids`).subscribe({
      next: (res) => this.idsSet.set(new Set(res.data)),
      error: () => {},
    });
  }

  isFavorite(productId: number): boolean {
    return this.idsSet().has(productId);
  }

  /** Bascule l'état ; renvoie l'observable de l'appel, ou of(false) si non connecté. */
  toggle(productId: number): Observable<boolean> {
    if (!this.auth.isLoggedIn()) {
      return of(false);
    }
    const isFav = this.isFavorite(productId);
    const request = isFav
      ? this.http.delete<ApiResponse<null>>(`${this.api}/${productId}`)
      : this.http.post<ApiResponse<unknown>>(`${this.api}/${productId}`, {});

    return request.pipe(
      map(() => !isFav),
      tap((nowFav) => {
        this.idsSet.update((set) => {
          const next = new Set(set);
          if (nowFav) {
            next.add(productId);
          } else {
            next.delete(productId);
          }
          return next;
        });
      }),
    );
  }

  reset(): void {
    this.idsSet.set(new Set());
    this.loaded = false;
  }
}
