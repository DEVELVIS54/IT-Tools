import { computed, inject, Injectable, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable, of } from 'rxjs';
import { catchError, finalize, map, shareReplay, switchMap, tap } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { LoginPayload, RegisterPayload, ResetPasswordPayload, User } from '../models/user';

/**
 * Authentification SPA par cookie (Laravel Sanctum).
 * 1. GET /sanctum/csrf-cookie  -> cookie XSRF-TOKEN
 * 2. POST /api/v1/auth/login   -> cookie de session
 * Angular renvoie automatiquement l'en-tête X-XSRF-TOKEN sur les POST/PUT/DELETE.
 */
@Injectable({ providedIn: 'root' })
export class AuthService {
  private readonly http = inject(HttpClient);
  private readonly api = `${environment.apiUrl}/auth`;

  private readonly currentUser = signal<User | null>(null);
  private loaded = false;
  private loading$: Observable<User | null> | null = null;

  readonly user = this.currentUser.asReadonly();
  readonly isLoggedIn = computed(() => this.currentUser() !== null);
  readonly isAdmin = computed(() => this.currentUser()?.is_admin === true);

  /** Charge l'utilisateur connecté une seule fois (démarrage de l'app, guards). */
  ensureLoaded(): Observable<User | null> {
    if (this.loaded) {
      return of(this.currentUser());
    }
    this.loading$ ??= this.http.get<ApiResponse<User>>(`${this.api}/me`).pipe(
      map((res) => res.data),
      catchError(() => of(null)),
      tap((user) => this.setUser(user)),
      finalize(() => (this.loading$ = null)),
      shareReplay(1),
    );
    return this.loading$;
  }

  register(payload: RegisterPayload): Observable<User> {
    return this.withCsrf(() => this.http.post<ApiResponse<User>>(`${this.api}/register`, payload)).pipe(
      map((res) => res.data),
      tap((user) => this.setUser(user)),
    );
  }

  login(payload: LoginPayload): Observable<User> {
    return this.withCsrf(() => this.http.post<ApiResponse<User>>(`${this.api}/login`, payload)).pipe(
      map((res) => res.data),
      tap((user) => this.setUser(user)),
    );
  }

  logout(): Observable<void> {
    return this.http.post<ApiResponse<null>>(`${this.api}/logout`, {}).pipe(
      map(() => undefined),
      finalize(() => this.clear()),
    );
  }

  forgotPassword(email: string): Observable<string> {
    return this.withCsrf(() =>
      this.http.post<ApiResponse<null>>(`${this.api}/forgot-password`, { email }),
    ).pipe(map((res) => res.message ?? ''));
  }

  resetPassword(payload: ResetPasswordPayload): Observable<string> {
    return this.withCsrf(() =>
      this.http.post<ApiResponse<null>>(`${this.api}/reset-password`, payload),
    ).pipe(map((res) => res.message ?? ''));
  }

  resendVerification(): Observable<string> {
    return this.http
      .post<ApiResponse<null>>(`${this.api}/email/verification-notification`, {})
      .pipe(map((res) => res.message ?? ''));
  }

  /** Met à jour l'utilisateur affiché (après modification du profil). */
  refreshUser(user: User): void {
    this.setUser(user);
  }

  /** Oublie l'utilisateur côté front (après déconnexion ou réponse 401). */
  clear(): void {
    this.setUser(null);
  }

  private setUser(user: User | null): void {
    this.currentUser.set(user);
    this.loaded = true;
  }

  private withCsrf<T>(request: () => Observable<T>): Observable<T> {
    return this.http.get<void>('/sanctum/csrf-cookie').pipe(switchMap(request));
  }
}
