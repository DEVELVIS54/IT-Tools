<?php

namespace App\Notifications;

use App\Enums\OrderStatus;
use App\Models\Order;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/** E-mails de suivi : expédiée, livrée, annulée (cahier des charges, section 7). */
class OrderStatusNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct(public readonly Order $order, public readonly OrderStatus $status) {}

    public function via($notifiable): array
    {
        return ['mail'];
    }

    public function toMail($notifiable): MailMessage
    {
        $ref = $this->order->reference;
        $suivi = rtrim((string) config('ittools.frontend_url'), '/').'/mon-compte?onglet=commandes';

        $mail = (new MailMessage)->greeting('Bonjour '.$notifiable->first_name.',');

        return match ($this->status) {
            OrderStatus::Expediee => $mail
                ->subject("Votre commande {$ref} est expédiée")
                ->line("Bonne nouvelle : votre commande {$ref} vient d'être expédiée.")
                ->action('Suivre ma commande', $suivi),
            OrderStatus::Livree => $mail
                ->subject("Votre commande {$ref} est livrée")
                ->line("Votre commande {$ref} a été livrée. Merci de votre confiance !")
                ->action('Voir ma commande', $suivi),
            OrderStatus::Annulee => $mail
                ->subject("Votre commande {$ref} a été annulée")
                ->line("Votre commande {$ref} a été annulée.")
                ->line($this->order->cancel_reason ? 'Motif : '.$this->order->cancel_reason : '')
                ->action('Voir mes commandes', $suivi),
            default => $mail->subject("Mise à jour de votre commande {$ref}")
                ->line('Le statut de votre commande a changé.'),
        };
    }
}
