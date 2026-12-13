import { Component, inject, OnDestroy, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { ChatService } from '../../core/services/chat.service';
import { EchoService } from '../../core/services/echo.service';
import { SettingsService } from '../../core/services/settings.service';
import { ChatMessage } from '../../core/models/chat';

@Component({
  selector: 'app-chat-widget',
  imports: [FormsModule, RouterLink],
  templateUrl: './chat-widget.html',
  styleUrl: './chat-widget.scss',
})
export class ChatWidget implements OnInit, OnDestroy {
  protected readonly auth = inject(AuthService);
  protected readonly settings = inject(SettingsService);
  private readonly chat = inject(ChatService);
  private readonly echo = inject(EchoService);

  protected readonly ouvert = signal(false);
  protected readonly messages = signal<ChatMessage[]>([]);
  protected readonly indisponible = signal(false);
  protected brouillon = '';
  private conversationId: number | null = null;
  private detache?: () => void;

  ngOnInit(): void {
    this.settings.load(); // sans effet si déjà chargés par App
  }

  ngOnDestroy(): void {
    this.detache?.();
  }

  basculer(): void {
    this.ouvert.update((v) => !v);
    if (this.ouvert() && this.auth.isLoggedIn() && this.conversationId === null) {
      this.chargerChat();
    }
  }

  private chargerChat(): void {
    this.chat.myThread().subscribe({
      next: (thread) => {
        this.conversationId = thread.conversation_id;
        this.messages.set(thread.messages);
        this.ecouter(thread.conversation_id);
      },
      error: () => this.indisponible.set(true),
    });
  }

  private ecouter(conversationId: number): void {
    this.detache = this.echo.listenToConversation(
      conversationId,
      (payload) => {
        const m = payload as ChatMessage;
        // N'ajoute que les messages des autres (les miens sont déjà affichés)
        if (m.sender_id !== this.auth.user()?.id) {
          this.messages.update((list) => [...list, m]);
        }
      },
      () => this.indisponible.set(true),
    );
  }

  envoyer(): void {
    const body = this.brouillon.trim();
    if (!body) {
      return;
    }
    this.brouillon = '';
    this.chat.send(body).subscribe({
      next: (m) => this.messages.update((list) => [...list, m]),
      error: () => this.indisponible.set(true),
    });
  }

  whatsapp(): string | null {
    return this.settings.whatsappLink();
  }

  telephone(): string | null {
    return this.settings.phoneLink();
  }
}
