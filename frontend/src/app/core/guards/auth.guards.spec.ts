import { TestBed } from '@angular/core/testing';
import { ActivatedRouteSnapshot, Route, Router, RouterStateSnapshot, UrlTree } from '@angular/router';
import { provideRouter } from '@angular/router';
import { Observable, firstValueFrom, of } from 'rxjs';
import { adminGuard, authGuard, guestGuard } from './auth.guards';
import { AuthService } from '../services/auth.service';
import { User } from '../models/user';

function fakeUser(isAdmin: boolean): User {
  return {
    id: 1,
    first_name: 'Test',
    last_name: 'User',
    full_name: 'Test User',
    email: 't@ittools.test',
    phone: null,
    role: isAdmin ? 'admin' : 'client',
    is_admin: isAdmin,
    email_verified: true,
    personalization_consent: false,
    created_at: '',
  };
}

function setup(user: User | null) {
  TestBed.configureTestingModule({
    providers: [provideRouter([]), { provide: AuthService, useValue: { ensureLoaded: () => of(user) } }],
  });
  return TestBed.inject(Router);
}

const route = {} as ActivatedRouteSnapshot;
const state = { url: '/mon-compte' } as RouterStateSnapshot;

async function run(result: unknown): Promise<boolean | UrlTree> {
  return firstValueFrom(result as Observable<boolean | UrlTree>);
}

describe('Guards', () => {
  it('authGuard redirige un visiteur vers /connexion avec retour', async () => {
    const router = setup(null);
    const res = await run(TestBed.runInInjectionContext(() => authGuard(route, state)));
    expect(router.serializeUrl(res as UrlTree)).toBe('/connexion?retour=%2Fmon-compte');
  });

  it('authGuard laisse passer un utilisateur connecté', async () => {
    setup(fakeUser(false));
    expect(await run(TestBed.runInInjectionContext(() => authGuard(route, state)))).toBe(true);
  });

  it('guestGuard renvoie un client connecté vers /mon-compte', async () => {
    const router = setup(fakeUser(false));
    const res = await run(TestBed.runInInjectionContext(() => guestGuard(route, state)));
    expect(router.serializeUrl(res as UrlTree)).toBe('/mon-compte');
  });

  it("adminGuard refuse l'espace admin à un client", async () => {
    const router = setup(fakeUser(false));
    const res = await run(TestBed.runInInjectionContext(() => adminGuard({} as Route, [], {} as never)));
    expect(router.serializeUrl(res as UrlTree)).toBe('/');
  });

  it("adminGuard autorise un administrateur", async () => {
    setup(fakeUser(true));
    expect(await run(TestBed.runInInjectionContext(() => adminGuard({} as Route, [], {} as never)))).toBe(true);
  });
});
