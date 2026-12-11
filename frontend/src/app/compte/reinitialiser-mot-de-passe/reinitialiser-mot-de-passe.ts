import { Component, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs/operators';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';
import { PASSWORD_PATTERN, passwordsMatch } from '../inscription/inscription';

@Component({
  selector: 'app-reinitialiser-mot-de-passe',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './reinitialiser-mot-de-passe.html',
  styleUrl: '../auth-form.scss',
})
export class ReinitialiserMotDePasse {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly params = inject(ActivatedRoute).snapshot.queryParamMap;

  protected readonly token = this.params.get('token') ?? '';
  protected readonly email = this.params.get('email') ?? '';

  protected readonly form = inject(NonNullableFormBuilder).group(
    {
      password: ['', [Validators.required, Validators.pattern(PASSWORD_PATTERN)]],
      password_confirmation: ['', Validators.required],
    },
    { validators: passwordsMatch },
  );

  protected readonly loading = signal(false);
  protected readonly error = signal('');

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.loading.set(true);
    this.error.set('');

    this.auth
      .resetPassword({ token: this.token, email: this.email, ...this.form.getRawValue() })
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: () => void this.router.navigate(['/connexion'], { queryParams: { reinitialise: 1 } }),
        error: (err) => {
          const { message, fields } = extractApiError(err);
          this.error.set(fields['password'] ?? fields['email'] ?? message);
        },
      });
  }
}
