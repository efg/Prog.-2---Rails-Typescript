import { useEffect, useState } from 'react'
import './App.css'

// The browser reaches the Rails API through the host-published port
// (docker-compose.yml maps 3000 -> 3000). CORS for this cross-origin
// fetch is enabled on the API side (see T5: config/initializers/cors.rb).
const API_BASE = 'http://localhost:3000'

export default function App() {
  const [messages, setMessages] = useState([])
  const [status, setStatus] = useState('loading') // loading | ready | error
  const [error, setError] = useState('')

  useEffect(() => {
    let cancelled = false
    setStatus('loading')

    fetch(`${API_BASE}/messages`)
      .then((res) => {
        if (!res.ok) throw new Error(`HTTP ${res.status}`)
        return res.json()
      })
      .then((data) => {
        if (!cancelled) {
          setMessages(data)
          setStatus('ready')
        }
      })
      .catch((err) => {
        if (!cancelled) {
          setError(err.message)
          setStatus('error')
        }
      })

    return () => {
      cancelled = true
    }
  }, [])

  return (
    <div className="app">
      <h1>Sample Messages</h1>
      <p className="hint">
        Fetched live from the Rails API at <code>{`${API_BASE}/messages`}</code>
      </p>

      {status === 'loading' && <p className="status">Loading messages…</p>}

      {status === 'error' && (
        <p className="status error">
          Could not load messages: {error} — is the API running (docker compose up)?
        </p>
      )}

      {status === 'ready' && (
        <ul className="messages">
          {messages.map((m) => (
            <li key={m.id} className="message">
              <h2>{m.title}</h2>
              <p>{m.body}</p>
              <footer>— {m.author}</footer>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
