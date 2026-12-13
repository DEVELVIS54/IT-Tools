<?php

namespace App\Exceptions;

use RuntimeException;

/** Levée quand un produit n'a plus assez de stock au moment de la commande. */
class StockException extends RuntimeException
{
    public function __construct(public readonly string $productName)
    {
        parent::__construct("Stock insuffisant pour « {$productName} ».");
    }
}
