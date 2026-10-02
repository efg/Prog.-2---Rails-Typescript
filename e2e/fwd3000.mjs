// localhost -> api forwarder for the headless-browser E2E check.
//
// The React app intentionally fetches `http://localhost:3000/messages`
// (the browser-side API URL). A browser running INSIDE a container sees
// "localhost" as that container, so we forward 127.0.0.1:3000 here to
// the compose service `api` on port 3000.
//
// Run: node fwd3000.mjs   (inside a container on the ts-ror-dev network)
import net from "node:net"

const TARGET_HOST = process.env.API_HOST || "api"
const TARGET_PORT = Number(process.env.API_PORT || 3000)

const server = net.createServer((client) => {
  const upstream = net.connect(TARGET_PORT, TARGET_HOST)
  client.pipe(upstream)
  upstream.pipe(client)
  client.on("error", () => upstream.destroy())
  upstream.on("error", () => client.destroy())
})

server.listen(3000, "127.0.0.1", () => {
  console.log(`forwarding 127.0.0.1:3000 -> ${TARGET_HOST}:${TARGET_PORT}`)
})
