<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;
use Illuminate\Support\Str;

/** Alerte envoyée à l'ANCIENNE adresse quand l'e-mail du compte change. */
class EmailChangedNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct(
        public readonly string $firstName,
        public readonly string $newEmail,
    ) {}

    public function via($notifiable): array
    {
        return ['mail'];
    }

    public function toMail($notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('IT Tools : l\'adresse e-mail de votre compte a changé')
            ->greeting('Bonjour '.$this->firstName.',')
            ->line('L\'adresse e-mail de votre compte IT Tools est maintenant '.Str::mask($this->newEmail, '*', 2, max(1, strpos($this->newEmail, '@') - 2)).'.')
            ->line('Si c\'est bien vous, vous n\'avez rien à faire.')
            ->line('Si ce n\'est pas vous, contactez-nous tout de suite : quelqu\'un connaît votre mot de passe.')
            ->salutation("L'équipe IT Tools");
    }
}
