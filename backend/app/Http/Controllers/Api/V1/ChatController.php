<?php

namespace App\Http\Controllers\Api\V1;

use App\Events\MessageSent;
use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\MessageRequest;
use App\Http\Resources\MessageResource;
use App\Models\Conversation;
use App\Models\User;
use App\Enums\UserRole;
use App\Notifications\NewChatMessageNotification;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/** Chat côté client : une conversation par client, avec l'administration. */
class ChatController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        $conversation = $this->conversationFor($request);

        // Marque comme lus les messages reçus de l'admin
        $conversation->messages()->whereNull('read_at')
            ->where('sender_id', '!=', $request->user()->id)->update(['read_at' => now()]);

        return ApiResponse::success([
            'conversation_id' => $conversation->id,
            'messages' => MessageResource::collection($conversation->messages()->with('sender')->get()),
        ]);
    }

    public function send(MessageRequest $request): JsonResponse
    {
        $user = $request->user();
        $conversation = $this->conversationFor($request);

        $message = DB::transaction(function () use ($conversation, $user, $request) {
            $message = $conversation->messages()->create([
                'sender_id' => $user->id,
                'body' => $request->validated()['body'],
            ]);
            $conversation->update(['last_message_at' => now()]);

            return $message;
        });

        broadcast(new MessageSent($message->load('sender')))->toOthers();

        // Prévient les admins par e-mail (ils ne sont pas toujours connectés)
        User::where('role', UserRole::Admin->value)->get()
            ->each->notify(new NewChatMessageNotification($message));

        return ApiResponse::success(new MessageResource($message), null, 201);
    }

    private function conversationFor(Request $request): Conversation
    {
        return Conversation::firstOrCreate(['user_id' => $request->user()->id]);
    }
}
