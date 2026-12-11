export interface Paginated<T> {
  items: T[];
  pagination: {
    current_page: number;
    last_page: number;
    per_page: number;
    total: number;
  };
}

export interface Category {
  id: number;
  name: string;
  slug: string;
  description: string | null;
  image_url: string | null;
  position: number;
  is_active: boolean;
  products_count?: number;
}

export interface Brand {
  id: number;
  name: string;
  slug: string;
  logo_url: string | null;
  products_count?: number;
}

export interface ProductImage {
  id: number;
  url_small: string;
  url_medium: string;
  url_large: string;
  alt: string | null;
  position: number;
}

export interface ProductListItem {
  id: number;
  name: string;
  slug: string;
  price: number;
  compare_at_price: number | null;
  discount_percent: number | null;
  in_stock: boolean;
  is_featured: boolean;
  brand?: string;
  category?: { name: string; slug: string };
  image?: { url_small: string; alt: string | null } | null;
}

export interface Product {
  id: number;
  name: string;
  slug: string;
  sku: string;
  short_description: string | null;
  description: string | null;
  price: number;
  compare_at_price: number | null;
  discount_percent: number | null;
  stock: number;
  in_stock: boolean;
  low_stock: boolean;
  is_featured: boolean;
  is_active: boolean;
  specs: Record<string, string>;
  category?: Category;
  brand?: Brand;
  images: ProductImage[];
  created_at: string;
}

export interface ProductFormData {
  category_id: number | null;
  brand_id: number | null;
  name: string;
  sku: string;
  short_description: string | null;
  description: string | null;
  price: number;
  compare_at_price: number | null;
  stock: number;
  low_stock_threshold: number;
  specs: Record<string, string>;
  is_featured: boolean;
  is_active: boolean;
}
