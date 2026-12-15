import { Component } from '@angular/core';
import { RouterLink } from '@angular/router';

/** Pied de page : liens utiles, coordonnées du développeur et crédits. */
@Component({
  selector: 'app-footer',
  imports: [RouterLink],
  templateUrl: './footer.html',
  styleUrl: './footer.scss',
})
export class Footer {
  protected readonly annee = new Date().getFullYear();
}
