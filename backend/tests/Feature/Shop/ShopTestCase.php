<?php

namespace Tests\Feature\Shop;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use Tests\TestCase;

abstract class ShopTestCase extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200']]);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
    }

    protected function makeProduct(array $attrs = []): Product
    {
        static $n = 0;
        $n++;
        $category = Category::firstOrCreate(['slug' => 'cat'], ['name' => 'Catégorie']);
        $brand = Brand::firstOrCreate(['slug' => 'marque'], ['name' => 'Marque']);

        return Product::create(array_merge([
            'category_id' => $category->id,
            'brand_id' => $brand->id,
            'name' => "Produit {$n}",
            'slug' => "produit-{$n}",
            'sku' => "ITT-{$n}",
            'price' => 100000,
            'stock' => 10,
            'is_active' => true,
        ], $attrs));
    }
}
