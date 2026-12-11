import { Routes } from '@angular/router';
import { adminGuard, authGuard, guestGuard } from './core/guards/auth.guards';

export const routes: Routes = [
  {
    path: '',
    loadComponent: () => import('./catalogue/accueil/accueil').then((m) => m.Accueil),
    title: 'IT Tools : matériel informatique',
  },
  {
    path: 'connexion',
    canActivate: [guestGuard],
    loadComponent: () => import('./compte/connexion/connexion').then((m) => m.Connexion),
    title: 'Connexion | IT Tools',
  },
  {
    path: 'inscription',
    canActivate: [guestGuard],
    loadComponent: () => import('./compte/inscription/inscription').then((m) => m.Inscription),
    title: 'Créer un compte | IT Tools',
  },
  {
    path: 'mot-de-passe-oublie',
    canActivate: [guestGuard],
    loadComponent: () =>
      import('./compte/mot-de-passe-oublie/mot-de-passe-oublie').then((m) => m.MotDePasseOublie),
    title: 'Mot de passe oublié | IT Tools',
  },
  {
    path: 'reinitialiser-mot-de-passe',
    loadComponent: () =>
      import('./compte/reinitialiser-mot-de-passe/reinitialiser-mot-de-passe').then(
        (m) => m.ReinitialiserMotDePasse,
      ),
    title: 'Nouveau mot de passe | IT Tools',
  },
  {
    path: 'mon-compte',
    canActivate: [authGuard],
    loadComponent: () => import('./compte/mon-compte/mon-compte').then((m) => m.MonCompte),
    title: 'Mon compte | IT Tools',
  },
  {
    path: 'admin',
    canMatch: [adminGuard],
    loadChildren: () => import('./admin/admin.routes').then((m) => m.ADMIN_ROUTES),
  },
  { path: '**', redirectTo: '' },
];
