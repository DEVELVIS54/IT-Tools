import { HttpErrorResponse } from '@angular/common/http';
import { ApiResponse } from '../../core/models/api';

export interface ApiError {
  message: string;
  fields: Record<string, string>;
}

/** Transforme une erreur HTTP Laravel en message global + premier message par champ. */
export function extractApiError(err: unknown): ApiError {
  if (!(err instanceof HttpErrorResponse)) {
    return { message: 'Une erreur est survenue.', fields: {} };
  }

  const body = (err.error ?? null) as Partial<ApiResponse<unknown>> | null;
  const fields: Record<string, string> = {};
  for (const [key, value] of Object.entries(body?.errors ?? {})) {
    fields[key] = Array.isArray(value) ? value[0] : String(value);
  }

  let message = body?.message ?? '';
  if (!message) {
    message =
      err.status === 0
        ? 'Serveur injoignable. Réessayez dans un instant.'
        : err.status === 419
          ? 'Votre session a expiré. Rechargez la page.'
          : 'Une erreur est survenue.';
  }
  return { message, fields };
}

/** N'accepte que les chemins internes (anti redirection ouverte). */
export function safeReturnUrl(url: string | null, fallback: string): string {
  return url && /^\/(?!\/)/.test(url) ? url : fallback;
}
