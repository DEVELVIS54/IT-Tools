export interface CartItem {
  product_id: number;
  name: string;
  slug: string;
  price: number;
  quantity: number;
  line_total: number;
  stock: number;
  in_stock: boolean;
  image: string | null;
}

export interface Cart {
  id: number;
  items: CartItem[];
  count: number;
  subtotal: number;
}

export interface Address {
  id: number;
  label: string | null;
  full_name: string;
  phone: string;
  city: string;
  district: string | null;
  street: string | null;
  details: string | null;
  is_default: boolean;
}

export interface OrderItem {
  product_id: number;
  product_name: string;
  product_sku: string;
  unit_price: number;
  quantity: number;
  line_total: number;
  slug?: string;
}

export type OrderStatus = 'en_attente' | 'payee' | 'expediee' | 'livree' | 'annulee';

export interface Order {
  id: number;
  reference: string;
  status: OrderStatus;
  status_label: string;
  subtotal: number;
  discount: number;
  shipping_fee: number;
  total: number;
  shipping_address: Record<string, string | null>;
  items?: OrderItem[];
  payment_status?: string;
  paid_at?: string | null;
  shipped_at?: string | null;
  delivered_at?: string | null;
  created_at: string;
}
