import { Component, inject, OnInit, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../../core/models/api';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

/** Tableau de bord provisoire (complet au J8) : vérifie l'accès admin côté serveur. */
@Component({
  selector: 'app-tableau-de-bord',
  template: `
    <section class="admin">
      <h1>Administration</h1>
      <p>Connecté en tant que <strong>{{ auth.user()?.full_name }}</strong>.</p>
      <p class="check" [class.ok]="serverCheck() === 'ok'">
        Vérification serveur :
        {{ serverCheck() === 'ok' ? 'accès administrateur confirmé par Laravel' : serverCheck() }}
      </p>
      <p class="muted">Produits, commandes, clients et statistiques arrivent aux jours J3 et J8.</p>
    </section>
  `,
  styles: `
    .admin { max-width: 960px; margin: 48px auto; padding: 0 24px; }
    h1 { font-size: 2rem; font-weight: 800; margin: 0 0 16px; }
    .check { padding: 12px 0; border-top: 1px solid var(--itt-border); border-bottom: 1px solid var(--itt-border); }
    .check.ok { color: var(--itt-green); font-weight: 600; }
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
