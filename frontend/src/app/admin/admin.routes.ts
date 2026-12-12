import { Routes } from '@angular/router';
import { AdminLayout } from './admin-layout/admin-layout';

/** Espace admin chargé à la demande (lazy loading). */
export const ADMIN_ROUTES: Routes = [
  {
    path: '',
    component: AdminLayout,
    children: [
      {
        path: '',
        loadComponent: () => import('./tableau-de-bord/tableau-de-bord').then((m) => m.TableauDeBord),
        title: 'Administration | IT Tools',
      },
      {
        path: 'produits',
        loadComponent: () => import('./produits/produits').then((m) => m.Produits),
        title: 'Produits | Admin IT Tools',
      },
      {
        path: 'produits/nouveau',
        loadComponent: () => import('./produit-form/produit-form').then((m) => m.ProduitForm),
        title: 'Nouveau produit | Admin IT Tools',
      },
      {
        path: 'produits/:id',
        loadComponent: () => import('./produit-form/produit-form').then((m) => m.ProduitForm),
        title: 'Modifier le produit | Admin IT Tools',
      },
      {
        path: 'messages',
        loadComponent: () => import('./messagerie/messagerie').then((m) => m.Messagerie),
        title: 'Messages | Admin IT Tools',
      },
      {
        path: 'categories',
        loadComponent: () => import('./categories/categories').then((m) => m.Categories),
        title: 'Catégories | Admin IT Tools',
      },
    ],
  },
];
