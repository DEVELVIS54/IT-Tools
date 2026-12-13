import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import type Echo from 'laravel-echo';
import { environment } from '../../../environments/environment';

type EchoInstance = Echo<'reverb' | 'pusher'>;

/**
 * Connexion temps réel : Reverb (Docker / VPS) ou Pusher (Render), selon l'environnement.
 * L'autorisation des canaux privés passe par HttpClient : le jeton XSRF et le
 * cookie de session sont donc envoyés automatiquement (Sanctum).
 *
 * laravel-echo et pusher-js sont chargés à la demande, au premier abonnement :
 * ils ne pèsent plus sur le chargement initial du site.
 */
@Injectable({ providedIn: 'root' })
export class EchoService {
  private readonly http = inject(HttpClient);
  private echo: Promise<EchoInstance> | null = null;

  private instance(): Promise<EchoInstance> {
    this.echo ??= Promise.all([import('laravel-echo'), import('pusher-js')])
      .then(([{ default: EchoCtor }, { default: Pusher }]) => {
        (window as unknown as { Pusher: typeof Pusher }).Pusher = Pusher;

        const rt = environment.realtime;
        // Reverb (Docker / VPS) : serveur WebSocket du projet. Pusher (Render) : service hébergé.
        const connexion =
          rt.broadcaster === 'pusher'
            ? { broadcaster: 'pusher' as const, key: rt.key, cluster: rt.cluster, forceTLS: true }
            : {
                broadcaster: 'reverb' as const,
                key: rt.key,
                wsHost: rt.host,
                wsPort: rt.port,
                wssPort: rt.port,
                forceTLS: rt.scheme === 'https',
                enabledTransports: ['ws', 'wss'] as ('ws' | 'wss')[],
              };

        return new EchoCtor({
          ...connexion,
          authorizer: (channel: { name: string }) => ({
            authorize: (socketId: string, callback: (error: Error | null, data: unknown) => void) => {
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
        } as never) as EchoInstance;
      })
      .catch((error) => {
        this.echo = null; // nouvel essai possible plus tard
        throw error;
      });
    return this.echo;
  }

  /**
   * Écoute l'événement message.sent sur le canal privé d'une conversation.
   * Renvoie tout de suite une fonction de désabonnement, utilisable même si la
   * connexion n'est pas encore établie.
   */
  listenToConversation(
    conversationId: number,
    onMessage: (payload: unknown) => void,
    onError?: () => void,
  ): () => void {
    const name = `conversation.${conversationId}`;
    let actif = true;

    this.instance()
      .then((echo) => {
        if (actif) {
          echo.private(name).listen('.message.sent', onMessage);
        }
      })
      .catch(() => onError?.());

    return () => {
      actif = false;
      this.echo
        ?.then((echo) => {
          try {
            echo.leave(name);
          } catch {
            /* ignore */
          }
        })
        .catch(() => {});
    };
  }

  disconnect(): void {
    this.echo?.then((echo) => echo.disconnect()).catch(() => {});
    this.echo = null;
  }
}
