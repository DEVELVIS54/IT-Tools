import { Component, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs/operators';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError, safeReturnUrl } from '../../shared/utils/api-error';

@Component({
  selector: 'app-connexion',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './connexion.html',
  styleUrl: '../auth-form.scss',
})
export class Connexion {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly route = inject(ActivatedRoute);

  protected readonly form = inject(NonNullableFormBuilder).group({
    email: ['', [Validators.required, Validators.email]],
    password: ['', Validators.required],
    remember: [false],
  });

  protected readonly loading = signal(false);
  protected readonly error = signal('');
  protected readonly fieldErrors = signal<Record<string, string>>({});

  private readonly params = this.route.snapshot.queryParamMap;
  protected readonly info =
    this.params.get('verifie') === '1'
      ? 'Votre adresse e-mail est confirmée. Vous pouvez vous connecter.'
      : this.params.get('reinitialise') === '1'
        ? 'Mot de passe modifié. Connectez-vous avec le nouveau mot de passe.'
        : '';

  protected invalid(name: 'email' | 'password'): boolean {
    const control = this.form.controls[name];
    return (control.invalid && control.touched) || !!this.fieldErrors()[name];
  }

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.loading.set(true);
    this.error.set('');
    this.fieldErrors.set({});

    this.auth
      .login(this.form.getRawValue())
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: (user) => {
          const fallback = user.is_admin ? '/admin' : '/mon-compte';
          void this.router.navigateByUrl(safeReturnUrl(this.params.get('retour'), fallback));
        },
        error: (err) => {
          const { message, fields } = extractApiError(err);
          this.error.set(fields['email'] ?? message);
          this.fieldErrors.set(fields);
        },
      });
  }
}
