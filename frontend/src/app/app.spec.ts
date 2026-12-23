import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideRouter } from '@angular/router';
import { App } from './app';
import { AuthService } from './core/services/auth.service';
import { User } from './core/models/user';

describe('App', () => {
  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [App],
      providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()],
    }).compileComponents();
  });

  it("affiche l'en-tête avec les liens de connexion pour un visiteur", async () => {
    const fixture = TestBed.createComponent(App);
    await fixture.whenStable();
    const el = fixture.nativeElement as HTMLElement;
    expect(el.querySelector('app-header')).toBeTruthy();
    expect(el.textContent).toContain('Connexion');
    expect(el.textContent).toContain('Créer un compte');
  });

  it('recharge le panier à la connexion puis à la déconnexion', async () => {
    const fixture = TestBed.createComponent(App);
    const http = TestBed.inject(HttpTestingController);
    const auth = TestBed.inject(AuthService);
    const appels = () => http.match('/api/v1/cart').length;
    await fixture.whenStable();
    expect(appels()).toBe(1);

    auth.refreshUser({ id: 2, first_name: 'Awa' } as User);
    await fixture.whenStable();
    expect(appels()).toBe(1);

    // Simple modification du profil : même client, rien à recharger
    auth.refreshUser({ id: 2, first_name: 'Awa B.' } as User);
    await fixture.whenStable();
    expect(appels()).toBe(0);

    auth.clear();
    await fixture.whenStable();
    expect(appels()).toBe(1);
  });
});
