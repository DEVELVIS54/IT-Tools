import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { AuthService } from '../../core/services/auth.service';
import { CompteService } from '../../core/services/compte.service';
import { Address } from '../../core/models/shop';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-adresses',
  imports: [ReactiveFormsModule, FormsModule],
  templateUrl: './adresses.html',
  styleUrl: './adresses.scss',
})
export class Adresses implements OnInit {
  private readonly compte = inject(CompteService);
  private readonly auth = inject(AuthService);
  private readonly fb = inject(NonNullableFormBuilder);

  protected readonly addresses = signal<Address[]>([]);
  protected readonly editingId = signal<number | null>(null);
  protected readonly showForm = signal(false);
  protected readonly error = signal('');

  protected readonly form = this.fb.group({
    label: [''],
    full_name: ['', Validators.required],
    phone: ['', Validators.required],
    city: ['', Validators.required],
    district: [''],
    street: [''],
    details: [''],
    is_default: [false],
  });

  ngOnInit(): void {
    this.charger();
  }

  ouvrirAjout(): void {
    this.editingId.set(null);
    this.form.reset();
    const u = this.auth.user();
    if (u) {
      this.form.patchValue({ full_name: `${u.first_name} ${u.last_name}`.trim(), phone: u.phone ?? '' });
    }
    this.showForm.set(true);
  }

  modifier(a: Address): void {
    this.editingId.set(a.id);
    this.form.patchValue({
      label: a.label ?? '',
      full_name: a.full_name,
      phone: a.phone,
      city: a.city,
      district: a.district ?? '',
      street: a.street ?? '',
      details: a.details ?? '',
      is_default: a.is_default,
    });
    this.showForm.set(true);
  }

  enregistrer(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.error.set('');
    const data = this.form.getRawValue();
    const req = this.editingId()
      ? this.compte.updateAddress(this.editingId()!, data)
      : this.compte.createAddress(data);

    req.subscribe({
      next: () => {
        this.showForm.set(false);
        this.charger();
      },
      error: (e) => this.error.set(extractApiError(e).message),
    });
  }

  definirDefaut(a: Address): void {
    this.compte.setDefaultAddress(a.id).subscribe({ next: () => this.charger() });
  }

  supprimer(a: Address): void {
    if (confirm('Supprimer cette adresse ?')) {
      this.compte.deleteAddress(a.id).subscribe({ next: () => this.charger() });
    }
  }

  private charger(): void {
    this.compte.addresses().subscribe({ next: (l) => this.addresses.set(l) });
  }
}
