<?php

return [
    // sandbox (mode test) ou live. Le projet reste en sandbox (cahier des charges, section 6).
    'environment' => env('FEDAPAY_ENVIRONMENT', 'sandbox'),
    'public_key' => env('FEDAPAY_PUBLIC_KEY'),
    'secret_key' => env('FEDAPAY_SECRET_KEY'),
    'webhook_secret' => env('FEDAPAY_WEBHOOK_SECRET'),
    'currency' => 'XOF',

    // Numéro « Momo Test » de succès pré-rempli en sandbox (docs FedaPay,
    // « Numéros de test Mobile Money »). Ignoré en mode live.
    'test_phone' => env('FEDAPAY_TEST_PHONE', '64000001'),
    'test_country' => env('FEDAPAY_TEST_COUNTRY', 'bj'),

    // Sans clé secrète, on utilise la passerelle simulée (pratique en local).
    'driver' => env('FEDAPAY_SECRET_KEY') ? 'fedapay' : 'fake',
];
