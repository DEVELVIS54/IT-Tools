import { inject } from '@angular/core';
import { CanActivateFn, CanMatchFn, Router } from '@angular/router';
import { map } from 'rxjs/operators';
import { AuthService } from '../services/auth.service';

/** Page réservée aux utilisateurs connectés. */
export const authGuard: CanActivateFn = (_route, state) => {
  const router = inject(Router);
  return inject(AuthService)
    .ensureLoaded()
    .pipe(
      map((user) =>
        user ? true : router.createUrlTree(['/connexion'], { queryParams: { retour: state.url } }),
      ),
    );
};

/** Page réservée aux visiteurs non connectés (connexion, inscription...). */
export const guestGuard: CanActivateFn = () => {
  const router = inject(Router);
  return inject(AuthService)
    .ensureLoaded()
    .pipe(map((user) => (user ? router.createUrlTree([user.is_admin ? '/admin' : '/mon-compte']) : true)));
};

/** Espace admin : le module n'est même pas chargé pour un client (la vraie protection reste côté serveur). */
export const adminGuard: CanMatchFn = () => {
  const router = inject(Router);
  return inject(AuthService)
    .ensureLoaded()
    .pipe(
      map((user) => {
        if (user?.is_admin) {
          return true;
        }
        return router.createUrlTree(user ? ['/'] : ['/connexion'], user ? {} : { queryParams: { retour: '/admin' } });
      }),
    );
};
