<?php

namespace App\Notifications;

use App\Models\Message;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/** E-mail « Nouveau message dans le chat » quand le destinataire est hors ligne. */
class NewChatMessageNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct(public readonly Message $message) {}

    public function via($notifiable): array
    {
        return ['mail'];
    }

    public function toMail($notifiable): MailMessage
    {
        $extrait = str($this->message->body)->limit(120);

        return (new MailMessage)
            ->subject('Nouveau message sur IT Tools')
            ->greeting('Bonjour '.$notifiable->first_name.',')
            ->line('Vous avez reçu un nouveau message :')
            ->line('« '.$extrait.' »')
            ->action('Répondre', rtrim((string) config('ittools.frontend_url'), '/').'/mon-compte')
            ->salutation("L'équipe IT Tools");
    }
}
