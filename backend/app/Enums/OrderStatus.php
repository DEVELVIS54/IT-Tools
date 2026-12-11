<?php

namespace App\Enums;

/**
 * Cycle de vie strict : en_attente -> payee -> expediee -> livree, ou annulee.
 */
enum OrderStatus: string
{
    case EnAttente = 'en_attente';
    case Payee = 'payee';
    case Expediee = 'expediee';
    case Livree = 'livree';
    case Annulee = 'annulee';

    public function label(): string
    {
        return match ($this) {
            self::EnAttente => 'En attente',
            self::Payee => 'Payée',
            self::Expediee => 'Expédiée',
            self::Livree => 'Livrée',
            self::Annulee => 'Annulée',
        };
    }

    /** @return list<self> */
    public function nextAllowed(): array
    {
        return match ($this) {
            self::EnAttente => [self::Payee, self::Annulee],
            self::Payee => [self::Expediee, self::Annulee],
            self::Expediee => [self::Livree],
            self::Livree, self::Annulee => [],
        };
    }

    public function canTransitionTo(self $target): bool
    {
        return in_array($target, $this->nextAllowed(), true);
    }

    /** @return list<string> */
    public static function values(): array
    {
        return array_column(self::cases(), 'value');
    }
}
