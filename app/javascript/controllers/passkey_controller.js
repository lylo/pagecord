import { Controller } from "@hotwired/stimulus"
import { post } from "@rails/request.js"

// Asks the browser to create or use a passkey, then submits what it signed.
export default class extends Controller {
  static targets = ["credential", "message", "button"]
  static values = { method: String, options: Object, challengeUrl: String }

  connect() {
    this.buttonTarget.disabled = false
  }

  async ask() {
    this.buttonTarget.disabled = true
    this.messageTarget.textContent = ""

    try {
      const response = await post(this.challengeUrlValue, { responseKind: "json" })
      const { challenge } = await response.json
      const { id, response: reply } = await navigator.credentials[this.methodValue]({ publicKey: binary(this.optionsValue, challenge) })

      this.credentialTarget.value = JSON.stringify({ id, ...encoded(reply) })
      this.element.submit()
    } catch (error) {
      console.warn(error)
      this.messageTarget.textContent = messages[error.name] || "That didn't work. Reload the page and try again."
      this.buttonTarget.disabled = false
    }
  }
}

const messages = {
  NotAllowedError: "No passkey came back from your browser. Please try again.",
  InvalidStateError: "That passkey has already been added."
}

const withBinaryId = (item) => ({ ...item, id: decode(item.id) })

// The browser wants bytes where the server sends base64url text.
function binary({ user, excludeCredentials, allowCredentials, ...options }, challenge) {
  return {
    ...options,
    challenge: decode(challenge),
    ...(user && { user: withBinaryId(user) }),
    ...(excludeCredentials && { excludeCredentials: excludeCredentials.map(withBinaryId) }),
    ...(allowCredentials && { allowCredentials: allowCredentials.map(withBinaryId) })
  }
}

function encoded(reply) {
  const fields = ["clientDataJSON", "attestationObject", "authenticatorData", "signature"]

  return Object.fromEntries(fields.filter((field) => reply[field]).map((field) => [field, encode(reply[field])]))
}

function decode(text) {
  return Uint8Array.from(atob(text.replaceAll("-", "+").replaceAll("_", "/")), (character) => character.charCodeAt(0))
}

function encode(buffer) {
  return btoa(String.fromCharCode(...new Uint8Array(buffer)))
    .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "")
}
