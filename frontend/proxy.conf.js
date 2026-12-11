// Proxy du serveur de développement Angular : /api, /sanctum et /broadcasting vont vers Laravel.
// En local hors Docker : http://localhost:8000 ; dans Docker : API_TARGET=http://backend:8000
const target = process.env.API_TARGET || 'http://localhost:8000';

module.exports = {
  '/api': { target, secure: false, changeOrigin: true, logLevel: 'warn' },
  '/sanctum': { target, secure: false, changeOrigin: true, logLevel: 'warn' },
  '/broadcasting': { target, secure: false, changeOrigin: true, logLevel: 'warn' },
};
