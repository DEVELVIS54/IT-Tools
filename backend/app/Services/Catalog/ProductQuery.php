<?php

namespace App\Services\Catalog;

use App\Models\Product;
use App\Support\Like;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;

/**
 * Construit la requête du catalogue à partir des filtres, du tri et de la pagination.
 * Toutes les entrées viennent du client : elles sont validées ou typées ici.
 */
class ProductQuery
{
    private const PER_PAGE = 20;

    private const SORTS = [
        'recent' => ['created_at', 'desc'],
        'prix_asc' => ['price', 'asc'],
        'prix_desc' => ['price', 'desc'],
        'nom' => ['name', 'asc'],
        'populaire' => ['sales_count', 'desc'],
    ];

    /**
     * @param  bool  $adminScope  true : inclut les produits inactifs (espace admin)
     */
    public function paginate(Request $request, bool $adminScope = false): LengthAwarePaginator
    {
        $query = Product::query()
            ->with(['brand', 'category', 'mainImage'])
            ->when(! $adminScope, fn (Builder $q) => $q->active());

        $this->applyFilters($query, $request);
        $this->applySort($query, $request, $adminScope);

        $perPage = (int) $request->integer('per_page', self::PER_PAGE);
        $perPage = max(1, min($perPage, 60));

        return $query->paginate($perPage)->withQueryString();
    }

    private function applyFilters(Builder $query, Request $request): void
    {
        // Recherche plein texte simple (nom, description courte, SKU)
        if ($search = trim((string) $request->query('q', ''))) {
            $query->where(function (Builder $q) use ($search) {
                $q->whereLike('name', Like::contains($search))
                    ->orWhereLike('short_description', Like::contains($search))
                    ->orWhereLike('sku', Like::contains($search));
            });
        }

        // Catégorie par slug ou identifiant
        if ($category = $request->query('category')) {
            $query->whereHas('category', fn (Builder $q) => is_numeric($category)
                ? $q->whereKey((int) $category)
                : $q->where('slug', $category));
        }

        // Marques : une ou plusieurs (brand=novatek,kyron)
        $brands = $this->asList($request->query('brand'));
        if ($brands !== []) {
            $query->whereHas('brand', fn (Builder $q) => $q->whereIn('slug', $brands)->orWhereIn('id', array_filter($brands, 'is_numeric')));
        }

        // Fourchette de prix (FCFA)
        if (($min = $request->query('price_min')) !== null && is_numeric($min)) {
            $query->where('price', '>=', (int) $min);
        }
        if (($max = $request->query('price_max')) !== null && is_numeric($max)) {
            $query->where('price', '<=', (int) $max);
        }

        // Disponibilité
        if ($request->boolean('in_stock')) {
            $query->where('stock', '>', 0);
        }

        // Produits mis en avant
        if ($request->boolean('featured')) {
            $query->where('is_featured', true);
        }

        // Admin : filtre par statut d'activité
        if (($active = $request->query('active')) !== null && $active !== '') {
            $query->where('is_active', filter_var($active, FILTER_VALIDATE_BOOLEAN));
        }

        // Admin : filtre rupture / stock faible
        if ($request->query('stock_state') === 'out') {
            $query->where('stock', 0);
        } elseif ($request->query('stock_state') === 'low') {
            $query->whereColumn('stock', '<=', 'low_stock_threshold')->where('stock', '>', 0);
        }
    }

    private function applySort(Builder $query, Request $request, bool $adminScope): void
    {
        $key = (string) $request->query('sort', $adminScope ? 'recent' : 'populaire');
        [$column, $direction] = self::SORTS[$key] ?? self::SORTS[$adminScope ? 'recent' : 'populaire'];

        $query->orderBy($column, $direction)->orderBy('id', 'desc');
    }

    /** @return list<string> */
    private function asList(mixed $value): array
    {
        if (is_array($value)) {
            return array_values(array_filter(array_map('strval', $value)));
        }
        if (is_string($value) && $value !== '') {
            return array_values(array_filter(array_map('trim', explode(',', $value))));
        }

        return [];
    }
}
