import { Component, inject, signal } from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-mon-compte',
  templateUrl: './mon-compte.html',
  styleUrl: '../auth-form.scss',
})
export class MonCompte {
  protected readonly auth = inject(AuthService);
  protected readonly welcome = inject(ActivatedRoute).snapshot.queryParamMap.get('bienvenue') === '1';

  protected readonly sending = signal(false);
  protected readonly notice = signal('');

  resend(): void {
    this.sending.set(true);
    this.auth.resendVerification().subscribe({
      next: (message) => {
        this.notice.set(message);
        this.sending.set(false);
      },
      error: (err) => {
        this.notice.set(extractApiError(err).message);
        this.sending.set(false);
      },
    });
  }
}
