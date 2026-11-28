import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// https://vite.dev/config/
// host: true -> listen on 0.0.0.0 so the dev server is reachable from
// outside the container (compose port mapping, other containers, browser).
export default defineConfig({
  plugins: [react()],
  server: {
    host: true,
    port: 5173,
    strictPort: true,
    // Vite validates the request Host header; allow the compose service
    // name ("frontend") in addition to the default localhost hosts so the
    // app is reachable from other containers, host-mapped ports, and
    // host.docker.internal (Docker-outside-of-Docker clients that reach the
    // published port by the host's name).
    allowedHosts: ['frontend', 'localhost', 'host.docker.internal'],
  },
})
