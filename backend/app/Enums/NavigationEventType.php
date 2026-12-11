<?php

namespace App\Enums;

/** Événements de navigation enregistrés dans MongoDB (recommandations). */
enum NavigationEventType: string
{
    case ViewProduct = 'view_product';
    case ViewCategory = 'view_category';
    case Search = 'search';
    case AddToCart = 'add_to_cart';
}
