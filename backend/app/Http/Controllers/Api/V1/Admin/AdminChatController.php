<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Events\MessageSent;
use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\MessageRequest;
use App\Http\Resources\ConversationResource;
use App\Http\Resources\MessageResource;
use App\Models\Conversation;
use App\Notifications\NewChatMessageNotification;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/** Chat côté admin : liste des conversations et réponses. */
class AdminChatController extends Controller
{
    public function index(): JsonResponse
    {
        $conversations = Conversation::query()
            ->with(['client', 'latestMessage'])
            ->withCount(['messages as unread_count' => fn ($q) => $q->whereNull('read_at')
                ->whereHas('sender', fn ($s) => $s->where('role', 'client'))])
            ->orderByDesc('last_message_at')
            ->get();

        return ApiResponse::success(ConversationResource::collection($conversations));
    }

    public function show(Request $request, Conversation $conversation): JsonResponse
    {
        // Marque comme lus les messages du client
        $conversation->messages()->whereNull('read_at')
            ->where('sender_id', '!=', $request->user()->id)->update(['read_at' => now()]);

        return ApiResponse::success([
            'conversation_id' => $conversation->id,
            'client_name' => $conversation->client?->fullName(),
            'messages' => MessageResource::collection($conversation->messages()->with('sender')->get()),
        ]);
    }

    public function reply(MessageRequest $request, Conversation $conversation): JsonResponse
    {
        $admin = $request->user();

        $message = DB::transaction(function () use ($conversation, $admin, $request) {
            $message = $conversation->messages()->create([
                'sender_id' => $admin->id,
                'body' => $request->validated()['body'],
            ]);
            $conversation->update(['last_message_at' => now()]);

            return $message;
        });

        broadcast(new MessageSent($message->load('sender')))->toOthers();

        // Prévient le client par e-mail
        $conversation->client?->notify(new NewChatMessageNotification($message));

        return ApiResponse::success(new MessageResource($message), null, 201);
    }
}
