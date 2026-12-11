import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { AuthService } from './auth.service';
import { User } from '../models/user';

const client: User = {
  id: 2,
  first_name: 'Awa',
  last_name: 'Ouédraogo',
  full_name: 'Awa Ouédraogo',
  email: 'client@ittools.test',
  phone: null,
  role: 'client',
  is_admin: false,
  email_verified: true,
  personalization_consent: false,
  created_at: '2026-12-11T10:00:00Z',
};

describe('AuthService', () => {
  let service: AuthService;
  let http: HttpTestingController;

  beforeEach(() => {
    TestBed.configureTestingModule({
      providers: [provideHttpClient(), provideHttpClientTesting()],
    });
    service = TestBed.inject(AuthService);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => http.verify());

  it('demande le cookie CSRF puis se connecte', () => {
    let result: User | undefined;
    service.login({ email: client.email, password: 'Client@12345', remember: false }).subscribe((u) => (result = u));

    http.expectOne('/sanctum/csrf-cookie').flush(null);
    const req = http.expectOne('/api/v1/auth/login');
    expect(req.request.method).toBe('POST');
    req.flush({ data: client, message: 'ok', errors: null });

    expect(result?.email).toBe(client.email);
    expect(service.isLoggedIn()).toBe(true);
    expect(service.isAdmin()).toBe(false);
  });

  it("ensureLoaded n'appelle /me qu'une seule fois", () => {
    service.ensureLoaded().subscribe();
    service.ensureLoaded().subscribe();
    http.expectOne('/api/v1/auth/me').flush({ data: client, message: null, errors: null });

    service.ensureLoaded().subscribe();
    http.expectNone('/api/v1/auth/me');
    expect(service.user()?.id).toBe(2);
  });

  it('considère le visiteur comme non connecté si /me renvoie 401', () => {
    let result: User | null | undefined;
    service.ensureLoaded().subscribe((u) => (result = u));
    http.expectOne('/api/v1/auth/me').flush({ message: 'Non authentifié.' }, { status: 401, statusText: 'Unauthorized' });

    expect(result).toBeNull();
    expect(service.isLoggedIn()).toBe(false);
  });

  it("oublie l'utilisateur après la déconnexion", () => {
    service.login({ email: client.email, password: 'x', remember: false }).subscribe();
    http.expectOne('/sanctum/csrf-cookie').flush(null);
    http.expectOne('/api/v1/auth/login').flush({ data: client, message: null, errors: null });

    service.logout().subscribe();
    http.expectOne('/api/v1/auth/logout').flush({ data: null, message: 'ok', errors: null });
    expect(service.user()).toBeNull();
  });
});
