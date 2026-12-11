import { Component, inject, OnInit, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { RouterOutlet } from '@angular/router';
import { environment } from '../environments/environment';

interface HealthResponse {
  data: { status: string; time: string; mysql: boolean; mongodb: boolean };
  message: string;
}

@Component({
  selector: 'app-root',
  imports: [RouterOutlet],
  templateUrl: './app.html',
  styleUrl: './app.scss',
})
export class App implements OnInit {
  private readonly http = inject(HttpClient);

  protected readonly status = signal<'chargement' | 'ok' | 'erreur'>('chargement');
  protected readonly health = signal<HealthResponse['data'] | null>(null);

  ngOnInit(): void {
    this.http.get<HealthResponse>(`${environment.apiUrl}/health`).subscribe({
      next: (res) => {
        this.health.set(res.data);
        this.status.set('ok');
      },
      error: () => this.status.set('erreur'),
    });
  }
}
