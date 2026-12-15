import { Routes } from '@angular/router';
import { adminGuard, authGuard, guestGuard } from './core/guards/auth.guards';

export const routes: Routes = [
  {
    path: '',
    loadComponent: () => import('./catalogue/accueil/accueil').then((m) => m.Accueil),
    title: 'IT Tools : matériel informatique',
  },
  {
    path: 'catalogue',
    loadComponent: () => import('./catalogue/liste/liste').then((m) => m.Liste),
    title: 'Catalogue | IT Tools',
  },
  {
    path: 'categorie/:slug',
    loadComponent: () => import('./catalogue/liste/liste').then((m) => m.Liste),
    title: 'Catégorie | IT Tools',
  },
  {
    path: 'produit/:slug',
    loadComponent: () => import('./catalogue/fiche-produit/fiche-produit').then((m) => m.FicheProduit),
    title: 'Produit | IT Tools',
  },
  {
    path: 'panier',
    loadComponent: () => import('./panier/panier').then((m) => m.Panier),
    title: 'Mon panier | IT Tools',
  },
  {
    path: 'commande',
    canActivate: [authGuard],
    loadComponent: () => import('./commande/checkout/checkout').then((m) => m.Checkout),
    title: 'Commander | IT Tools',
  },
  {
    path: 'paiement/simulation',
    canActivate: [authGuard],
    loadComponent: () => import('./commande/paiement-simulation/paiement-simulation').then((m) => m.PaiementSimulation),
    title: 'Paiement | IT Tools',
  },
  {
    path: 'paiement/retour',
    canActivate: [authGuard],
    loadComponent: () => import('./commande/paiement-retour/paiement-retour').then((m) => m.PaiementRetour),
    title: 'Paiement | IT Tools',
  },
  {
    path: 'commande/confirmation/:id',
    canActivate: [authGuard],
    loadComponent: () => import('./commande/confirmation/confirmation').then((m) => m.Confirmation),
    title: 'Commande confirmée | IT Tools',
  },
  {
    path: 'favoris',
    canActivate: [authGuard],
    loadComponent: () => import('./catalogue/favoris/favoris').then((m) => m.Favoris),
    title: 'Mes favoris | IT Tools',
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
  {
    path: 'credits-photos',
    loadComponent: () => import('./shared/credits-photos/credits-photos').then((m) => m.CreditsPhotos),
    title: 'Crédits photos | IT Tools',
  },
  { path: '**', redirectTo: '' },
];
