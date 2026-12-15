import { Component } from '@angular/core';
import { CREDITS_PHOTOS } from './credits-photos.data';

/** Attribution des photos produits (licences Creative Commons de Wikimedia Commons). */
@Component({
  selector: 'app-credits-photos',
  templateUrl: './credits-photos.html',
  styleUrl: './credits-photos.scss',
})
export class CreditsPhotos {
  protected readonly credits = CREDITS_PHOTOS;
}
