import { Component, computed, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { AdminService } from '../../core/services/admin.service';
import { DashboardData } from '../../core/models/admin';
import { formatFcfa } from '../../shared/utils/format';

@Component({
  selector: 'app-tableau-de-bord',
  imports: [RouterLink],
  templateUrl: './tableau-de-bord.html',
  styleUrls: ['../admin.scss', './tableau-de-bord.scss'],
})
export class TableauDeBord implements OnInit {
  private readonly admin = inject(AdminService);
  protected readonly fcfa = formatFcfa;

  protected readonly data = signal<DashboardData | null>(null);
  protected readonly loading = signal(true);

  // Points du graphique (barres) calculés à partir des ventes sur 30 jours
  protected readonly chart = computed(() => {
    const chart = this.data()?.sales_chart ?? [];
    const max = Math.max(1, ...chart.map((d) => d.total));
    return chart.map((d, i) => ({
      x: chart.length > 1 ? (i / (chart.length - 1)) * 100 : 0,
      h: (d.total / max) * 100,
      date: d.date,
      total: d.total,
    }));
  });

  ngOnInit(): void {
    this.admin.dashboard().subscribe({
      next: (d) => {
        this.data.set(d);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  statutClasse(status: string): string {
    return status;
  }
}
