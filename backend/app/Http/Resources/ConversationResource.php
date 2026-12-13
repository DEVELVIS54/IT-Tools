<?php

namespace App\Http\Resources;

use App\Models\Conversation;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Conversation
 */
class ConversationResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'user_id' => $this->user_id,
            'client_name' => $this->client?->fullName(),
            'last_message' => $this->whenLoaded('latestMessage', fn () => $this->latestMessage?->body),
            'last_message_at' => $this->last_message_at?->toIso8601String(),
            'unread' => $this->when(isset($this->unread_count), fn () => (int) $this->unread_count),
        ];
    }
}
