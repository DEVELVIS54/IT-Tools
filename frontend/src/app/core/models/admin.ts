export interface DashboardData {
  today_sales: number;
  month_sales: number;
  pending_orders: number;
  out_of_stock: number;
  low_stock: number;
  failed_payments: number;
  sales_chart: { date: string; total: number }[];
  top_products: { product_id: number; name: string; quantity: number }[];
  recent_orders: AdminOrderRow[];
}

export interface AdminOrderRow {
  id: number;
  reference: string;
  client: string | null;
  total: number;
  status: string;
  status_label: string;
  created_at: string;
}

export interface Customer {
  id: number;
  full_name: string;
  email: string;
  phone: string | null;
  orders_count: number;
  is_blocked: boolean;
  email_verified: boolean;
  created_at: string;
}

export interface CustomerDetail {
  id: number;
  full_name: string;
  email: string;
  phone: string | null;
  is_blocked: boolean;
  total_spent: number;
  orders: AdminOrderRow[];
}

export interface PaymentRow {
  id: number;
  reference: string | null;
  client: string | null;
  method: string | null;
  amount: number;
  status: string;
  transaction_id: string | null;
  paid_at: string | null;
  created_at: string;
}
