<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

/*
| API IT Tools : toutes les routes sont versionnées sous /api/v1
| Format de réponse unique : { data, message, errors }
*/
Route::prefix('v1')->group(function () {

    Route::get('/health', function () {
        $mysql = rescue(fn () => (bool) DB::connection()->getPdo(), false, false);
        $mongodb = rescue(function () {
            DB::connection('mongodb')->table('navigation_events')->limit(1)->get();

            return true;
        }, false, false);

        return response()->json([
            'data' => [
                'status' => ($mysql && $mongodb) ? 'ok' : 'degrade',
                'time' => now()->toIso8601String(),
                'mysql' => $mysql,
                'mongodb' => $mongodb,
            ],
            'message' => 'API IT Tools opérationnelle',
            'errors' => null,
        ]);
    });

    Route::middleware('auth:sanctum')->get('/user', fn (Request $request) => [
        'data' => $request->user(),
        'message' => null,
        'errors' => null,
    ]);
});
