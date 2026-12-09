// Headless-Chromium end-to-end check via the Chrome DevTools Protocol.
//
// No npm dependencies: uses Node >= 21 globals (fetch, WebSocket).
// Drives a headless browser that:
//   1. loads the Vite/React dev server (http://frontend:5173/ by default),
//   2. lets React fetch http://localhost:3000/messages (cross-origin,
//      answered by the Rails API's CORS config - see e2e/fwd3000.mjs for
//      how "localhost:3000" is made to work inside the browser container),
//   3. asserts the sample messages actually rendered in the DOM.
//
// Usage (from a container on the stack's compose network, ts-ror-dev_default):
//   node fwd3000.mjs &            # forward localhost:3000 -> api:3000
//   <headless-shell binary> \
//     --headless --no-sandbox --disable-gpu --remote-debugging-port=9222 \
//     --user-data-dir=/tmp/chrome-e2e about:blank &
//   # The binary path depends on the Playwright image version
//   # (run `ls /ms-playwright` inside it to find yours):
//   #   v1.50.0-jammy: /ms-playwright/chromium_headless_shell-1155/chrome-linux/headless_shell
//   #   v1.57.0-jammy: /ms-playwright/chromium_headless_shell-1200/chrome-headless-shell-linux64/chrome-headless-shell
//   node browser-check.mjs        # this script
//
// Optional args: node browser-check.mjs [pageUrl] [cdpBaseUrl]
const PAGE_URL = process.argv[2] || "http://frontend:5173/"
const CDP = process.argv[3] || "http://127.0.0.1:9222"
const TIMEOUT_MS = Number(process.env.E2E_TIMEOUT_MS || 30000)

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

function cdp(ws) {
  let nextId = 0
  const pending = new Map()
  ws.addEventListener("message", (ev) => {
    const msg = JSON.parse(ev.data)
    if (msg.id && pending.has(msg.id)) {
      const { resolve, reject } = pending.get(msg.id)
      pending.delete(msg.id)
      msg.error ? reject(new Error(JSON.stringify(msg.error))) : resolve(msg.result)
    }
  })
  return (method, params = {}) =>
    new Promise((resolve, reject) => {
      const id = ++nextId
      pending.set(id, { resolve, reject })
      ws.send(JSON.stringify({ id, method, params }))
      setTimeout(() => {
        if (pending.has(id)) {
          pending.delete(id)
          reject(new Error(`CDP timeout: ${method}`))
        }
      }, 15000)
    })
}

async function main() {
  // 1. Open a new tab navigated to the app (newer Chrome wants PUT).
  let res = await fetch(`${CDP}/json/new?${encodeURIComponent(PAGE_URL)}`, {
    method: "PUT",
  })
  if (!res.ok) res = await fetch(`${CDP}/json/new?${encodeURIComponent(PAGE_URL)}`)
  if (!res.ok) throw new Error(`CDP target create failed: ${res.status}`)
  const target = await res.json()

  // 2. Connect to the page target.
  const ws = new WebSocket(target.webSocketDebuggerUrl)
  await new Promise((resolve, reject) => {
    ws.addEventListener("open", resolve, { once: true })
    ws.addEventListener("error", () => reject(new Error("CDP websocket error")), { once: true })
  })
  const send = cdp(ws)
  await send("Runtime.enable")
  await send("Page.enable")

  // 3. Poll until React has rendered the fetched messages (or timeout).
  const expr = `JSON.stringify({
    title: document.title,
    h1: document.querySelector("h1") ? document.querySelector("h1").textContent : null,
    status: document.querySelector(".status") ? document.querySelector(".status").textContent : null,
    count: document.querySelectorAll(".message").length,
    titles: Array.from(document.querySelectorAll(".message h2")).map(h => h.textContent),
    footers: Array.from(document.querySelectorAll(".message footer")).map(f => f.textContent),
    hint: document.querySelector(".hint") ? document.querySelector(".hint").textContent : null
  })`
  const deadline = Date.now() + TIMEOUT_MS
  let page = null
  while (Date.now() < deadline) {
    const out = await send("Runtime.evaluate", { expression: expr, returnByValue: true })
    page = JSON.parse(out.result.value)
    if (page.count > 0) break
    await sleep(750)
  }

  // 4. Report + assert.
  console.log("page:", JSON.stringify(page, null, 2))
  const problems = []
  if (!page.title || !page.title.includes("Sample Messages"))
    problems.push(`unexpected title: ${page.title}`)
  if (page.count < 3) problems.push(`expected >=3 rendered messages, got ${page.count}`)
  if (page.titles && !page.titles.includes("Welcome to the sample API"))
    problems.push(`seeded sample message missing from DOM: ${JSON.stringify(page.titles)}`)
  if (page.status && page.status.toLowerCase().includes("error"))
    problems.push(`app reported an error state: ${page.status}`)

  // Close the tab and the socket.
  try {
    await fetch(`${CDP}/json/close/${target.id}`)
  } catch {}
  ws.close()

  if (problems.length) {
    console.error("E2E FAILED:\n - " + problems.join("\n - "))
    process.exit(1)
  }
  console.log(`E2E OK: React rendered ${page.count} sample messages fetched from the Rails API.`)
}

main().catch((err) => {
  console.error("E2E ERROR:", err.message)
  process.exit(1)
})
