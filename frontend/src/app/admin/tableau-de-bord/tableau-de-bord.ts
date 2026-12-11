import { Component, inject, OnInit, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { RouterLink } from '@angular/router';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../../core/models/api';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

/** Tableau de bord provisoire (complet au J8). */
@Component({
  selector: 'app-tableau-de-bord',
  imports: [RouterLink],
  template: `
    <h1>Tableau de bord</h1>
    <p>Bonjour <strong>{{ auth.user()?.first_name }}</strong>, bienvenue dans l'administration d'IT Tools.</p>
    <p class="check" [class.ok]="serverCheck() === 'ok'">
      Accès serveur : {{ serverCheck() === 'ok' ? 'confirmé par Laravel' : serverCheck() }}
    </p>
    <div class="raccourcis">
      <a routerLink="/admin/produits" class="btn btn-primary btn-sm">Gérer les produits</a>
      <a routerLink="/admin/categories" class="btn btn-outline btn-sm">Gérer les catégories</a>
    </div>
    <p class="muted">Statistiques, commandes et clients arrivent au J8.</p>
  `,
  styles: `
    h1 { font-size: 1.7rem; font-weight: 800; margin: 0 0 16px; }
    .check { padding: 12px 0; border-top: 1px solid var(--itt-border); border-bottom: 1px solid var(--itt-border); }
    .check.ok { color: var(--itt-green); font-weight: 600; }
    .raccourcis { display: flex; gap: 12px; margin: 24px 0; flex-wrap: wrap; }
    .btn-sm { padding: 8px 18px; font-size: 0.9rem; }
    .muted { color: var(--itt-muted); }
  `,
})
export class TableauDeBord implements OnInit {
  private readonly http = inject(HttpClient);
  protected readonly auth = inject(AuthService);
  protected readonly serverCheck = signal('vérification…');

  ngOnInit(): void {
    this.http.get<ApiResponse<unknown>>(`${environment.apiUrl}/admin/ping`).subscribe({
      next: () => this.serverCheck.set('ok'),
      error: (err) => this.serverCheck.set(extractApiError(err).message),
    });
  }
}
