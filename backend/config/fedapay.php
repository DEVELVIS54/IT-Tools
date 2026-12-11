<?php

return [
    // sandbox (mode test) ou live. Le projet reste en sandbox (cahier des charges, section 6).
    'environment' => env('FEDAPAY_ENVIRONMENT', 'sandbox'),
    'public_key' => env('FEDAPAY_PUBLIC_KEY'),
    'secret_key' => env('FEDAPAY_SECRET_KEY'),
    'webhook_secret' => env('FEDAPAY_WEBHOOK_SECRET'),
    'currency' => 'XOF',

    // Sans clé secrète, on utilise la passerelle simulée (pratique en local).
    'driver' => env('FEDAPAY_SECRET_KEY') ? 'fedapay' : 'fake',
];
