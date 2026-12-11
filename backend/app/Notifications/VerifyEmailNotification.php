<?php

namespace App\Notifications;

use Illuminate\Auth\Notifications\VerifyEmail;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;

/** E-mail "Bienvenue + vérification de l'adresse" (envoyé via la file d'attente). */
class VerifyEmailNotification extends VerifyEmail implements ShouldQueue
{
    use Queueable;

    public function toMail($notifiable): MailMessage
    {
        $url = $this->verificationUrl($notifiable);

        return (new MailMessage)
            ->subject('Bienvenue sur IT Tools : confirmez votre adresse e-mail')
            ->greeting('Bonjour '.$notifiable->first_name.',')
            ->line('Bienvenue sur IT Tools ! Votre compte a bien été créé.')
            ->line('Pour pouvoir passer commande, confirmez votre adresse e-mail :')
            ->action('Confirmer mon adresse', $url)
            ->line('Ce lien est valable 60 minutes.')
            ->line("Si vous n'avez pas créé de compte, ignorez simplement cet e-mail.")
            ->salutation("L'équipe IT Tools");
    }
}
