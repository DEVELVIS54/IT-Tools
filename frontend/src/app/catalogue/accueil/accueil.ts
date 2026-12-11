import { Component, inject, OnInit, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../../core/models/api';

interface Health {
  status: string;
  time: string;
  mysql: boolean;
  mongodb: boolean;
}

/** Page d'accueil provisoire (vraie page au J4) : vérifie que l'API répond. */
@Component({
  selector: 'app-accueil',
  templateUrl: './accueil.html',
  styleUrl: './accueil.scss',
})
export class Accueil implements OnInit {
  private readonly http = inject(HttpClient);

  protected readonly status = signal<'chargement' | 'ok' | 'erreur'>('chargement');
  protected readonly health = signal<Health | null>(null);

  ngOnInit(): void {
    this.http.get<ApiResponse<Health>>(`${environment.apiUrl}/health`).subscribe({
      next: (res) => {
        this.health.set(res.data);
        this.status.set('ok');
      },
      error: () => this.status.set('erreur'),
    });
  }
}
