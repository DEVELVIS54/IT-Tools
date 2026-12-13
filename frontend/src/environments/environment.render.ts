// Build pour Render (ng build --configuration render) : temps reel via Pusher.
// __PUSHER_APP_KEY__ et __PUSHER_APP_CLUSTER__ sont remplaces au build par le
// Dockerfile Render (cles publiques, aucun secret ici).
export const environment = {
  production: true,
  apiUrl: '/api/v1',
  realtime: {
    broadcaster: 'pusher' as 'reverb' | 'pusher',
    key: '__PUSHER_APP_KEY__',
    cluster: '__PUSHER_APP_CLUSTER__',
    host: '',
    port: 443,
    scheme: 'https' as 'http' | 'https',
  },
};
