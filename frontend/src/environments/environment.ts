export const environment = {
  production: true,
  apiUrl: '/api/v1',
  realtime: {
    broadcaster: 'reverb' as 'reverb' | 'pusher',
    key: 'ittools-key',
    cluster: '',
    // Meme domaine que le site : Caddy route wss://DOMAINE/app vers Reverb.
    host: typeof window !== 'undefined' ? window.location.hostname : 'localhost',
    port: 443,
    scheme: 'https' as 'http' | 'https',
  },
};
