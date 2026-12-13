<?php

namespace Tests\Feature\Chat;

use App\Models\Conversation;
use App\Models\User;
use App\Notifications\NewChatMessageNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class ChatTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200'], 'broadcasting.default' => 'null']);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
    }

    public function test_un_visiteur_n_accede_pas_au_chat(): void
    {
        $this->getJson('/api/v1/chat')->assertUnauthorized();
    }

    public function test_le_client_cree_sa_conversation_et_envoie_un_message(): void
    {
        Notification::fake();
        $client = User::factory()->create();
        $admin = User::factory()->admin()->create();

        $this->actingAs($client, 'web')->postJson('/api/v1/chat', ['body' => 'Bonjour, une question.'])
            ->assertCreated()
            ->assertJsonPath('data.body', 'Bonjour, une question.')
            ->assertJsonPath('data.is_admin', false);

        $this->assertDatabaseHas('conversations', ['user_id' => $client->id]);
        $this->assertDatabaseHas('messages', ['body' => 'Bonjour, une question.', 'sender_id' => $client->id]);
        Notification::assertSentTo($admin, NewChatMessageNotification::class);
    }

    public function test_le_client_voit_ses_messages(): void
    {
        $client = User::factory()->create();
        $this->actingAs($client, 'web')->postJson('/api/v1/chat', ['body' => 'Premier message']);

        $this->actingAs($client, 'web')->getJson('/api/v1/chat')
            ->assertOk()
            ->assertJsonPath('data.messages.0.body', 'Premier message');
    }

    public function test_message_vide_refuse(): void
    {
        $client = User::factory()->create();
        $this->actingAs($client, 'web')->postJson('/api/v1/chat', ['body' => ''])
            ->assertStatus(422)->assertJsonValidationErrors(['body']);
    }

    public function test_l_admin_liste_les_conversations_et_repond(): void
    {
        Notification::fake();
        $client = User::factory()->create();
        $admin = User::factory()->admin()->create();

        $conversation = Conversation::create(['user_id' => $client->id, 'last_message_at' => now()]);
        $conversation->messages()->create(['sender_id' => $client->id, 'body' => 'Besoin d aide']);

        $this->actingAs($admin, 'web')->getJson('/api/v1/admin/chat/conversations')
            ->assertOk()
            ->assertJsonPath('data.0.unread', 1)
            ->assertJsonPath('data.0.client_name', $client->fullName());

        $this->actingAs($admin, 'web')
            ->postJson("/api/v1/admin/chat/conversations/{$conversation->id}/reply", ['body' => 'Bonjour, je vous ecoute.'])
            ->assertCreated()
            ->assertJsonPath('data.is_admin', true);

        Notification::assertSentTo($client, NewChatMessageNotification::class);
    }

    public function test_un_client_n_accede_pas_au_chat_admin(): void
    {
        $client = User::factory()->create();
        $this->actingAs($client, 'web')->getJson('/api/v1/admin/chat/conversations')->assertForbidden();
    }

    public function test_les_messages_admin_sont_marques_lus_a_l_ouverture(): void
    {
        $client = User::factory()->create();
        $admin = User::factory()->admin()->create();
        $conversation = Conversation::create(['user_id' => $client->id, 'last_message_at' => now()]);
        $conversation->messages()->create(['sender_id' => $client->id, 'body' => 'Coucou']);

        $this->actingAs($admin, 'web')->getJson("/api/v1/admin/chat/conversations/{$conversation->id}")->assertOk();

        $this->assertNull($conversation->messages()->whereNull('read_at')->first());
    }

    public function test_parametres_publics_de_la_boutique(): void
    {
        \App\Models\Setting::put('contact', 'contact.whatsapp', '+22600000000');

        $this->getJson('/api/v1/settings')
            ->assertOk()
            ->assertJsonPath('data.shop_name', 'IT Tools')
            ->assertJsonPath('data.contact_whatsapp', '+22600000000');
    }
}