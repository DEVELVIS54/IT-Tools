<?php

use App\Models\Conversation;
use App\Models\User;
use Illuminate\Support\Facades\Broadcast;

Broadcast::channel('App.Models.User.{id}', function ($user, $id) {
    return (string) $user->id === (string) $id;
});

/**
 * Canal privé d'une conversation : seul le client propriétaire ou un admin
 * peut l'écouter (cahier des charges, section 11 : canaux privés Reverb).
 */
Broadcast::channel('conversation.{conversationId}', function (User $user, int $conversationId) {
    if ($user->isAdmin()) {
        return true;
    }

    return Conversation::where('id', $conversationId)->where('user_id', $user->id)->exists();
});
