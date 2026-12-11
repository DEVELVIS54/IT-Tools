import { Component, inject, signal } from '@angular/core';
import {
  AbstractControl,
  NonNullableFormBuilder,
  ReactiveFormsModule,
  ValidationErrors,
  Validators,
} from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs/operators';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

/** Au moins 8 caractères, une lettre et un chiffre (même règle que Laravel). */
export const PASSWORD_PATTERN = /^(?=.*[A-Za-z])(?=.*\d).{8,}$/;

export function passwordsMatch(group: AbstractControl): ValidationErrors | null {
  const password = group.get('password')?.value;
  const confirmation = group.get('password_confirmation')?.value;
  return password && confirmation && password !== confirmation ? { mismatch: true } : null;
}

type Field = 'first_name' | 'last_name' | 'email' | 'phone' | 'password' | 'password_confirmation';

@Component({
  selector: 'app-inscription',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './inscription.html',
  styleUrl: '../auth-form.scss',
})
export class Inscription {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);

  protected readonly form = inject(NonNullableFormBuilder).group(
    {
      first_name: ['', [Validators.required, Validators.maxLength(80)]],
      last_name: ['', [Validators.required, Validators.maxLength(80)]],
      email: ['', [Validators.required, Validators.email]],
      phone: ['', [Validators.maxLength(30)]],
      password: ['', [Validators.required, Validators.pattern(PASSWORD_PATTERN)]],
      password_confirmation: ['', Validators.required],
    },
    { validators: passwordsMatch },
  );

  protected readonly loading = signal(false);
  protected readonly error = signal('');
  protected readonly fieldErrors = signal<Record<string, string>>({});

  protected invalid(name: Field): boolean {
    const control = this.form.controls[name];
    return (control.invalid && control.touched) || !!this.fieldErrors()[name];
  }

  protected serverError(name: Field): string {
    return this.fieldErrors()[name] ?? '';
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
      .register(this.form.getRawValue())
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: () => void this.router.navigate(['/mon-compte'], { queryParams: { bienvenue: 1 } }),
        error: (err) => {
          const { message, fields } = extractApiError(err);
          this.error.set(message);
          this.fieldErrors.set(fields);
        },
      });
  }
}
