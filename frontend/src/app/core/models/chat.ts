export interface ChatMessage {
  id: number;
  conversation_id: number;
  sender_id: number;
  is_admin: boolean;
  body: string;
  read_at?: string | null;
  created_at: string;
}

export interface Conversation {
  id: number;
  user_id: number;
  client_name: string | null;
  last_message: string | null;
  last_message_at: string | null;
  unread: number;
}

export interface ShopSettings {
  shop_name: string;
  slogan: string | null;
  announcement: string | null;
  contact_phone: string | null;
  contact_whatsapp: string | null;
  contact_email: string | null;
  shipping_fee: number;
  free_shipping_threshold: number;
}
