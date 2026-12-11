import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { inject } from '@angular/core';
import { Router } from '@angular/router';
import { catchError, throwError } from 'rxjs';
import { AuthService } from '../services/auth.service';

/** Session expirée (401) : on oublie l'utilisateur et on renvoie vers la connexion. */
export const authInterceptor: HttpInterceptorFn = (req, next) => {
  const auth = inject(AuthService);
  const router = inject(Router);

  return next(req).pipe(
    catchError((err: unknown) => {
      const isSessionCheck = req.url.endsWith('/auth/me') || req.url.endsWith('/auth/logout');
      if (err instanceof HttpErrorResponse && err.status === 401 && !isSessionCheck) {
        auth.clear();
        void router.navigate(['/connexion'], { queryParams: { retour: router.url } });
      }
      return throwError(() => err);
    }),
  );
};
