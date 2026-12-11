import { Routes } from '@angular/router';

/** Espace admin chargé à la demande (lazy loading). */
export const ADMIN_ROUTES: Routes = [
  {
    path: '',
    loadComponent: () => import('./tableau-de-bord/tableau-de-bord').then((m) => m.TableauDeBord),
    title: 'Administration | IT Tools',
  },
];
