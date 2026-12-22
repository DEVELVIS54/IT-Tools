<?php

namespace App\Support;

/** Motif LIKE « contient » : % et _ saisis par l'utilisateur sont cherchés tels quels. */
final class Like
{
    private const MAX_LENGTH = 100;

    public static function contains(string $term): string
    {
        return '%'.addcslashes(mb_substr($term, 0, self::MAX_LENGTH), '%_\\').'%';
    }
}
