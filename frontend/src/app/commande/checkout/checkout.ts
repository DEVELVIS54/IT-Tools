import { Component, computed, inject, OnInit, signal } from '@angular/core';
import { FormsModule, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { CartService } from '../../core/services/cart.service';
import { AuthService } from '../../core/services/auth.service';
import { CompteService } from '../../core/services/compte.service';
import { Address } from '../../core/models/shop';
import { formatFcfa } from '../../shared/utils/format';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-checkout',
  imports: [ReactiveFormsModule, FormsModule, RouterLink],
  templateUrl: './checkout.html',
  styleUrl: './checkout.scss',
})
export class Checkout implements OnInit {
  protected readonly cart = inject(CartService);
  private readonly compte = inject(CompteService);
  private readonly auth = inject(AuthService);
  protected readonly enregistrerAdresse = signal(true);
  private readonly router = inject(Router);
  private readonly fb = inject(NonNullableFormBuilder);
  protected readonly fcfa = formatFcfa;

  protected readonly addresses = signal<Address[]>([]);
  protected readonly selectedAddressId = signal<number | null>(null);
  protected readonly useNew = signal(false);
  protected readonly promoCode = signal('');
  protected readonly discount = signal(0);
  protected readonly promoMessage = signal('');
  protected readonly placing = signal(false);
  protected readonly error = signal('');

  protected readonly livraison = 1500;

  protected readonly total = computed(() => Math.max(0, this.cart.subtotal() - this.discount()) + this.livraison);

  protected readonly form = this.fb.group({
    full_name: ['', [Validators.required, Validators.maxLength(160)]],
    phone: ['', [Validators.required, Validators.maxLength(30), Validators.pattern(/^[0-9+\s().-]{6,30}$/)]],
    city: ['', [Validators.required, Validators.maxLength(100)]],
    district: [''],
    street: [''],
    details: [''],
  });

  ngOnInit(): void {
    this.cart.load();
    const u = this.auth.user();
    if (u) {
      this.form.patchValue({ full_name: `${u.first_name} ${u.last_name}`.trim(), phone: u.phone ?? '' });
    }
    this.compte.addresses().subscribe({
      next: (list) => {
        this.addresses.set(list);
        const def = list.find((a) => a.is_default) ?? list[0];
        if (def) {
          this.selectedAddressId.set(def.id);
        } else {
          this.useNew.set(true);
        }
      },
    });
  }

  choisir(id: number): void {
    this.selectedAddressId.set(id);
    this.useNew.set(false);
  }

  nouvelleAdresse(): void {
    this.useNew.set(true);
    this.selectedAddressId.set(null);
  }

  appliquerPromo(): void {
    const code = this.promoCode().trim();
    if (!code) {
      return;
    }
    this.promoMessage.set('');
    this.compte.checkPromo(code).subscribe({
      next: (res) => {
        this.discount.set(res.discount);
        this.promoMessage.set(`Code « ${res.code} » appliqué : −${this.fcfa(res.discount)}`);
      },
      error: (e) => {
        this.discount.set(0);
        this.promoMessage.set(extractApiError(e).message);
      },
    });
  }

  commander(): void {
    this.error.set('');

    const payload: { address_id?: number; address?: Partial<Address>; promo_code?: string; save_address?: boolean } = {};
    if (this.useNew()) {
      if (this.form.invalid) {
        this.form.markAllAsTouched();
        return;
      }
      payload.address = this.form.getRawValue();
      payload.save_address = this.enregistrerAdresse();
    } else if (this.selectedAddressId()) {
      payload.address_id = this.selectedAddressId()!;
    } else {
      this.error.set('Choisissez ou saisissez une adresse de livraison.');
      return;
    }
    if (this.promoCode().trim() && this.discount() > 0) {
      payload.promo_code = this.promoCode().trim();
    }

    this.placing.set(true);
    this.compte.checkout(payload).subscribe({
      next: (order) => {
        this.cart.load();
        void this.router.navigate(['/commande/confirmation', order.id]);
      },
      error: (e) => {
        this.error.set(extractApiError(e).message);
        this.placing.set(false);
      },
    });
  }
}
