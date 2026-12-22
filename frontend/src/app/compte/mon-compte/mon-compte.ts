import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { CompteService } from '../../core/services/compte.service';
import { Adresses } from '../adresses/adresses';
import { Commandes } from '../commandes/commandes';
import { extractApiError } from '../../shared/utils/api-error';

type Onglet = 'profil' | 'securite' | 'adresses' | 'commandes';

@Component({
  selector: 'app-mon-compte',
  imports: [ReactiveFormsModule, FormsModule, Adresses, Commandes],
  templateUrl: './mon-compte.html',
  styleUrl: './mon-compte.scss',
})
export class MonCompte implements OnInit {
  protected readonly auth = inject(AuthService);
  private readonly compte = inject(CompteService);
  private readonly fb = inject(NonNullableFormBuilder);
  private readonly route = inject(ActivatedRoute);

  protected readonly onglet = signal<Onglet>('profil');

  protected readonly profilMsg = signal('');
  protected readonly profilErr = signal('');
  protected readonly mdpMsg = signal('');
  protected readonly mdpErr = signal('');
  protected readonly envoiVerif = signal('');

  protected readonly profil = this.fb.group({
    first_name: ['', Validators.required],
    last_name: ['', Validators.required],
    email: ['', [Validators.required, Validators.email]],
    phone: ['', [Validators.maxLength(30), Validators.pattern(/^[0-9+\s().-]{6,30}$/)]],
    current_password: [''],
  });

  /** Changer d'e-mail exige le mot de passe actuel (vérifié par le serveur). */
  protected emailModifie(): boolean {
    return this.profil.controls.email.value !== this.auth.user()?.email;
  }

  protected readonly motDePasse = this.fb.group({
    current_password: ['', Validators.required],
    password: ['', [Validators.required, Validators.minLength(8)]],
    password_confirmation: ['', Validators.required],
  });

  ngOnInit(): void {
    const onglet = this.route.snapshot.queryParamMap.get('onglet') as Onglet | null;
    if (onglet && ['profil', 'securite', 'adresses', 'commandes'].includes(onglet)) {
      this.onglet.set(onglet);
    }
    const u = this.auth.user();
    if (u) {
      this.profil.patchValue({ first_name: u.first_name, last_name: u.last_name, email: u.email, phone: u.phone ?? '' });
    }
  }

  enregistrerProfil(): void {
    if (this.profil.invalid) {
      this.profil.markAllAsTouched();
      return;
    }
    this.profilMsg.set('');
    this.profilErr.set('');
    const { current_password, ...donnees } = this.profil.getRawValue();
    const emailModifie = this.emailModifie();
    if (emailModifie && !current_password) {
      this.profilErr.set("Saisissez votre mot de passe actuel pour changer d'adresse e-mail.");
      return;
    }
    this.compte.updateProfile(emailModifie ? { ...donnees, current_password } : donnees).subscribe({
      next: (user) => {
        // Bug corrigé : l'utilisateur en mémoire n'était jamais rafraîchi, le numéro
        // semblait donc « non enregistré » en revenant sur la page.
        this.auth.refreshUser(user);
        this.profil.patchValue({ first_name: user.first_name, last_name: user.last_name, email: user.email, phone: user.phone ?? '', current_password: '' });
        this.profilMsg.set(emailModifie ? 'Profil mis à jour. Confirmez votre nouvelle adresse e-mail.' : 'Profil mis à jour.');
      },
      error: (e) => this.profilErr.set(this.premiereErreur(e)),
    });
  }

  changerMotDePasse(): void {
    if (this.motDePasse.invalid) {
      this.motDePasse.markAllAsTouched();
      return;
    }
    this.mdpMsg.set('');
    this.mdpErr.set('');
    const v = this.motDePasse.getRawValue();
    this.compte.updatePassword(v.current_password, v.password, v.password_confirmation).subscribe({
      next: (msg) => {
        this.mdpMsg.set(msg || 'Mot de passe modifié.');
        this.motDePasse.reset();
      },
      error: (e) => this.mdpErr.set(this.premiereErreur(e)),
    });
  }

  /** Message précis du champ en erreur, sinon le message général. */
  private premiereErreur(e: unknown): string {
    const { message, fields } = extractApiError(e);
    return Object.values(fields)[0] ?? message;
  }

  renvoyerVerification(): void {
    this.auth.resendVerification().subscribe({ next: (m) => this.envoiVerif.set(m) });
  }
}
