import { Component, inject, OnDestroy, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ChatService } from '../../core/services/chat.service';
import { EchoService } from '../../core/services/echo.service';
import { ChatMessage, Conversation } from '../../core/models/chat';

@Component({
  selector: 'app-messagerie',
  imports: [FormsModule],
  templateUrl: './messagerie.html',
  styleUrls: ['../admin.scss', './messagerie.scss'],
})
export class Messagerie implements OnInit, OnDestroy {
  private readonly chat = inject(ChatService);
  private readonly echo = inject(EchoService);

  protected readonly conversations = signal<Conversation[]>([]);
  protected readonly messages = signal<ChatMessage[]>([]);
  protected readonly activeId = signal<number | null>(null);
  protected readonly activeName = signal('');
  protected brouillon = '';
  private detache?: () => void;

  ngOnInit(): void {
    this.charger();
  }

  ngOnDestroy(): void {
    this.detache?.();
  }

  charger(): void {
    this.chat.conversations().subscribe({ next: (c) => this.conversations.set(c) });
  }

  ouvrir(c: Conversation): void {
    this.detache?.();
    this.activeId.set(c.id);
    this.activeName.set(c.client_name ?? 'Client');
    this.chat.conversation(c.id).subscribe({
      next: (thread) => {
        this.messages.set(thread.messages);
        this.ecouter(c.id);
        this.charger();
      },
    });
  }

  private ecouter(id: number): void {
    try {
      this.detache = this.echo.listenToConversation(id, (payload) => {
        const m = payload as ChatMessage;
        if (m.is_admin === false) {
          this.messages.update((list) => [...list, m]);
        }
      });
    } catch {
      /* temps réel indisponible, non bloquant */
    }
  }

  envoyer(): void {
    const body = this.brouillon.trim();
    const id = this.activeId();
    if (!body || !id) {
      return;
    }
    this.brouillon = '';
    this.chat.reply(id, body).subscribe({
      next: (m) => this.messages.update((list) => [...list, m]),
    });
  }
}
