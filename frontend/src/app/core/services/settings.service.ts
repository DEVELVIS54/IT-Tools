import { HttpClient } from '@angular/common/http';
import { inject, Injectable, signal } from '@angular/core';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { ShopSettings } from '../models/chat';

/** Paramètres publics de la boutique (contact, bandeau, livraison). */
@Injectable({ providedIn: 'root' })
export class SettingsService {
  private readonly http = inject(HttpClient);
  private readonly settingsSig = signal<ShopSettings | null>(null);

  readonly settings = this.settingsSig.asReadonly();

  load(): void {
    this.http.get<ApiResponse<ShopSettings>>(`${environment.apiUrl}/settings`).subscribe({
      next: (res) => this.settingsSig.set(res.data),
      error: () => {},
    });
  }

  whatsappLink(message = 'Bonjour, je vous contacte depuis IT Tools.'): string | null {
    const num = this.settingsSig()?.contact_whatsapp?.replace(/[^0-9]/g, '');
    return num ? `https://wa.me/${num}?text=${encodeURIComponent(message)}` : null;
  }

  phoneLink(): string | null {
    const num = this.settingsSig()?.contact_phone?.replace(/[^0-9+]/g, '');
    return num ? `tel:${num}` : null;
  }
}
