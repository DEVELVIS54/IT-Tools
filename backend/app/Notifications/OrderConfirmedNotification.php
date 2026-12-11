<?php

namespace App\Notifications;

use App\Models\Order;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/** E-mail « Confirmation de commande » (récapitulatif), cahier section 7. */
class OrderConfirmedNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct(public readonly Order $order) {}

    public function via($notifiable): array
    {
        return ['mail'];
    }

    public function toMail($notifiable): MailMessage
    {
        $mail = (new MailMessage)
            ->subject('Votre commande '.$this->order->reference.' est enregistrée')
            ->greeting('Bonjour '.$notifiable->first_name.',')
            ->line('Merci pour votre commande '.$this->order->reference.'. Voici le récapitulatif :');

        foreach ($this->order->items as $item) {
            $mail->line('• '.$item->quantity.' × '.$item->product_name.' — '.number_format($item->line_total, 0, ',', ' ').' FCFA');
        }

        return $mail
            ->line('Total : '.number_format($this->order->total, 0, ',', ' ').' FCFA (livraison comprise).')
            ->line('Il reste à régler le paiement pour lancer la préparation.')
            ->action('Payer ma commande', rtrim((string) config('ittools.frontend_url'), '/').'/mon-compte?onglet=commandes')
            ->salutation("L'équipe IT Tools");
    }
}
