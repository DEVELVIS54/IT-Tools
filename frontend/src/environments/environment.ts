export const environment = {
  production: true,
  apiUrl: '/api/v1',
  reverb: {
    key: 'ittools-key',
    // Meme domaine que le site : Caddy route wss://DOMAINE/app vers Reverb.
    host: typeof window !== 'undefined' ? window.location.hostname : 'localhost',
    port: 443,
    scheme: 'https' as 'http' | 'https',
  },
};
