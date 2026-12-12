import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { ChatMessage, Conversation } from '../models/chat';

interface ChatThread {
  conversation_id: number;
  client_name?: string;
  messages: ChatMessage[];
}

/** Chat : côté client et côté admin. */
@Injectable({ providedIn: 'root' })
export class ChatService {
  private readonly http = inject(HttpClient);
  private readonly api = environment.apiUrl;

  /* ---- Client ---- */
  myThread(): Observable<ChatThread> {
    return this.http.get<ApiResponse<ChatThread>>(`${this.api}/chat`).pipe(map((r) => r.data));
  }

  send(body: string): Observable<ChatMessage> {
    return this.http.post<ApiResponse<ChatMessage>>(`${this.api}/chat`, { body }).pipe(map((r) => r.data));
  }

  /* ---- Admin ---- */
  conversations(): Observable<Conversation[]> {
    return this.http
      .get<ApiResponse<Conversation[]>>(`${this.api}/admin/chat/conversations`)
      .pipe(map((r) => r.data));
  }

  conversation(id: number): Observable<ChatThread> {
    return this.http
      .get<ApiResponse<ChatThread>>(`${this.api}/admin/chat/conversations/${id}`)
      .pipe(map((r) => r.data));
  }

  reply(id: number, body: string): Observable<ChatMessage> {
    return this.http
      .post<ApiResponse<ChatMessage>>(`${this.api}/admin/chat/conversations/${id}/reply`, { body })
      .pipe(map((r) => r.data));
  }
}
