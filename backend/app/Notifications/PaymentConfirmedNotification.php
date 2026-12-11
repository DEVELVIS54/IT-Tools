<?php

namespace App\Notifications;

use App\Models\Order;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/** E-mail « Confirmation de paiement » (cahier des charges, section 7). */
class PaymentConfirmedNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct(public readonly Order $order) {}

    public function via($notifiable): array
    {
        return ['mail'];
    }

    public function toMail($notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('Paiement confirmé : commande '.$this->order->reference)
            ->greeting('Bonjour '.$notifiable->first_name.',')
            ->line('Nous avons bien reçu votre paiement pour la commande '.$this->order->reference.'.')
            ->line('Montant payé : '.number_format($this->order->total, 0, ',', ' ').' FCFA.')
            ->line('Votre commande est en cours de préparation.')
            ->action('Suivre ma commande', rtrim((string) config('ittools.frontend_url'), '/').'/mon-compte?onglet=commandes')
            ->salutation("L'équipe IT Tools");
    }
}
