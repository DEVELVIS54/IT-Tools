import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import Echo from 'laravel-echo';
import Pusher from 'pusher-js';
import { environment } from '../../../environments/environment';

type EchoInstance = Echo<'reverb'>;

/**
 * Connexion temps réel au serveur Reverb (WebSocket).
 * L'autorisation des canaux privés passe par HttpClient : le jeton XSRF et le
 * cookie de session sont donc envoyés automatiquement (Sanctum).
 */
@Injectable({ providedIn: 'root' })
export class EchoService {
  private readonly http = inject(HttpClient);
  private echo: EchoInstance | null = null;

  private instance(): EchoInstance {
    if (this.echo) {
      return this.echo;
    }
    (window as unknown as { Pusher: typeof Pusher }).Pusher = Pusher;

    this.echo = new Echo({
      broadcaster: 'reverb',
      key: environment.reverb.key,
      wsHost: environment.reverb.host,
      wsPort: environment.reverb.port,
      wssPort: environment.reverb.port,
      forceTLS: environment.reverb.scheme === 'https',
      enabledTransports: ['ws', 'wss'],
      authorizer: (channel) => ({
        authorize: (socketId, callback) => {
          firstValueFrom(
            this.http.post<{ auth: string }>('/broadcasting/auth', {
              socket_id: socketId,
              channel_name: channel.name,
            }),
          )
            .then((data) => callback(null, data))
            .catch((error) => callback(error instanceof Error ? error : new Error('auth'), null));
        },
      }),
    });
    return this.echo;
  }

  /** Écoute l'événement message.sent sur le canal privé d'une conversation. */
  listenToConversation(conversationId: number, onMessage: (payload: unknown) => void): () => void {
    const name = `conversation.${conversationId}`;
    this.instance().private(name).listen('.message.sent', onMessage);

    return () => {
      try {
        this.instance().leave(name);
      } catch {
        /* ignore */
      }
    };
  }

  disconnect(): void {
    this.echo?.disconnect();
    this.echo = null;
  }
}
