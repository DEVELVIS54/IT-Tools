import { HttpClient } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../../core/models/api';
import { SettingsService } from '../../core/services/settings.service';
import { extractApiError } from '../../shared/utils/api-error';

interface ParametresBoutique {
  contact_phone: string | null;
  contact_whatsapp: string | null;
  contact_email: string | null;
  shop_address: string | null;
  announcement: string | null;
  shipping_fee: number | null;
  free_shipping_threshold: number | null;
}

const TEL = /^[0-9+\s().-]{6,30}$/;

/** Coordonnées de la boutique : numéros utilisés par les boutons Appeler / WhatsApp du site. */
@Component({
  selector: 'app-admin-parametres',
  imports: [ReactiveFormsModule],
  templateUrl: './parametres.html',
  styleUrls: ['../admin.scss', './parametres.scss'],
})
export class Parametres implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly settings = inject(SettingsService);
  private readonly api = `${environment.apiUrl}/admin/settings`;

  protected readonly message = signal('');
  protected readonly erreur = signal('');
  protected readonly enCours = signal(false);

  protected readonly form = inject(NonNullableFormBuilder).group({
    contact_phone: ['', [Validators.pattern(TEL)]],
    contact_whatsapp: ['', [Validators.pattern(TEL)]],
    contact_email: ['', [Validators.email]],
    shop_address: [''],
    announcement: ['', [Validators.maxLength(200)]],
    shipping_fee: [0, [Validators.min(0)]],
    free_shipping_threshold: [0, [Validators.min(0)]],
  });

  ngOnInit(): void {
    this.http
      .get<ApiResponse<ParametresBoutique>>(this.api)
      .pipe(map((r) => r.data))
      .subscribe({ next: (p) => this.remplir(p), error: (e) => this.erreur.set(extractApiError(e).message) });
  }

  enregistrer(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.message.set('');
    this.erreur.set('');
    this.enCours.set(true);
    this.http
      .put<ApiResponse<ParametresBoutique>>(this.api, this.form.getRawValue())
      .subscribe({
        next: (r) => {
          this.remplir(r.data);
          this.settings.load(true);
          this.message.set(r.message ?? 'Paramètres enregistrés.');
          this.enCours.set(false);
        },
        error: (e) => {
          this.erreur.set(extractApiError(e).message);
          this.enCours.set(false);
        },
      });
  }

  protected invalide(champ: keyof ParametresBoutique): boolean {
    const c = this.form.controls[champ];
    return c.invalid && c.touched;
  }

  private remplir(p: ParametresBoutique): void {
    this.form.patchValue({
      contact_phone: p.contact_phone ?? '',
      contact_whatsapp: p.contact_whatsapp ?? '',
      contact_email: p.contact_email ?? '',
      shop_address: p.shop_address ?? '',
      announcement: p.announcement ?? '',
      shipping_fee: p.shipping_fee ?? 0,
      free_shipping_threshold: p.free_shipping_threshold ?? 0,
    });
  }
}
