import { HttpErrorResponse } from '@angular/common/http';
import { extractApiError, safeReturnUrl } from './api-error';

describe('extractApiError', () => {
  it('récupère le message et la première erreur de chaque champ', () => {
    const err = new HttpErrorResponse({
      status: 422,
      error: { data: null, message: 'Données invalides.', errors: { email: ['Déjà utilisé.', 'autre'] } },
    });
    expect(extractApiError(err)).toEqual({ message: 'Données invalides.', fields: { email: 'Déjà utilisé.' } });
  });

  it('donne un message clair quand le serveur est injoignable', () => {
    expect(extractApiError(new HttpErrorResponse({ status: 0 })).message).toContain('injoignable');
  });
});

describe('safeReturnUrl', () => {
  it('accepte un chemin interne', () => expect(safeReturnUrl('/mon-compte', '/')).toBe('/mon-compte'));
  it('refuse une URL externe', () => expect(safeReturnUrl('//evil.com', '/')).toBe('/'));
  it('refuse une URL absolue', () => expect(safeReturnUrl('https://evil.com', '/')).toBe('/'));
});
