export const environment = {
  production: false,
  apiUrl: '/api/v1',
  realtime: {
    broadcaster: 'reverb' as 'reverb' | 'pusher',
    key: 'ittools-key',
    cluster: '',
    host: 'localhost',
    port: 8081,
    scheme: 'http' as 'http' | 'https',
  },
};
