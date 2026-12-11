<?php

use Illuminate\Support\Facades\Schedule;

// Annule les commandes non payées après 30 min, toutes les 5 minutes (section 15.5)
Schedule::command('orders:cancel-stale')->everyFiveMinutes()->withoutOverlapping();
