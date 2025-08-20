// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import topbar from "../vendor/topbar"

let csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")

let Hooks = {}
Hooks.CarouselKeys = {
  mounted() {
    this.keyHandler = (e) => {
      if (e.key === 'ArrowRight') this.pushEvent("next", {})
      if (e.key === 'ArrowLeft') this.pushEvent("prev", {})
      if (e.key.toLowerCase && e.key.toLowerCase() === 'p') this.pushEvent("toggle_play", {})
      if (e.key.toLowerCase && e.key.toLowerCase() === 'f') this.toggleFullscreen()
    }
    window.addEventListener('keydown', this.keyHandler)
    // Autoplay interval (controlled by server-side :playing assign)
    this.interval = null
    this.startAutoplay()

    // support explicit fullscreen button inside the container
    this.fullscreenBtn = this.el.querySelector('#fullscreen-btn')
    if (this.fullscreenBtn) {
      this.fullscreenClick = () => this.toggleFullscreen()
      this.fullscreenBtn.addEventListener('click', this.fullscreenClick)
    }

    document.addEventListener('fullscreenchange', () => this.syncFullscreenClass())
  },
  updated() {
    // Sync autoplay based on current UI state after LV patch
    this.syncAutoplay()
  },
  destroyed() {
    if (this.interval) clearInterval(this.interval)
    if (this.keyHandler) window.removeEventListener('keydown', this.keyHandler)
    if (this.fullscreenBtn && this.fullscreenClick) {
      this.fullscreenBtn.removeEventListener('click', this.fullscreenClick)
    }
  }
}

// UploadChoose: turns a hidden file input into a single visible button
Hooks.UploadChoose = {
  mounted() {
    // The hook is mounted on the form. Find the hidden input and the button.
    this.input = this.el.querySelector('input[type="file"]')
    this.button = this.el.querySelector('button[data-role="upload-photo"]')
    if (!this.input || !this.button) return
    this.onClick = (e) => {
      e.preventDefault()
      this.input.click()
    }
    this.button.addEventListener('click', this.onClick)

    // Keyboard activation on the button (Enter/Space)
    this.onButtonKey = (e) => {
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault()
        this.input.click()
      }
    }
    this.button.addEventListener('keydown', this.onButtonKey)

    // Hitting Enter on the form will either open the picker (no entries)
    // or submit the form when uploads are complete.
    this.onFormKey = (e) => {
      if (e.key !== 'Enter') return
      // Avoid submitting an empty form or reloading the page
      e.preventDefault()
      if (!this.hasEntries()) {
        this.input.click()
      } else if (!this.hasIncomplete()) {
        this.pushEvent('save', {})
      }
    }
    this.el.addEventListener('keydown', this.onFormKey)
  },
  destroyed() {
    if (this.button && this.onClick) {
      this.button.removeEventListener('click', this.onClick)
    }
    if (this.button && this.onButtonKey) {
      this.button.removeEventListener('keydown', this.onButtonKey)
    }
    if (this.onFormKey) {
      this.el.removeEventListener('keydown', this.onFormKey)
    }
  },
  hasEntries() {
    return this.el.querySelectorAll('#upload-progress progress').length > 0
  },
  hasIncomplete() {
    const nodes = this.el.querySelectorAll('#upload-progress progress')
    for (const p of nodes) {
      const val = Number(p.getAttribute('value') || '0')
      if (val < 100) return true
    }
    return false
  }
}

// CopyClipboard: copies provided value to the clipboard
Hooks.CopyClipboard = {
  mounted() {
    this.onClick = async (e) => {
      e.preventDefault()
      const val = this.el.getAttribute('data-clipboard-value') || ''
      try {
        await navigator.clipboard?.writeText?.(val)
        this.showCopied()
      } catch (_e) {
        // fallback: select text if sibling exists
        this.showCopied('Failed')
      }
    }
    this.el.addEventListener('click', this.onClick)
  },
  destroyed() {
    if (this.onClick) this.el.removeEventListener('click', this.onClick)
  },
  showCopied(label = 'Copied!') {
    const original = this.el.textContent
    this.el.textContent = label
    setTimeout(() => (this.el.textContent = original), 1200)
  }
}

// AutoHideFlash: clears LiveView flash after a timeout by sending lv:clear-flash
Hooks.AutoHideFlash = {
  mounted() {
    const key = this.el.getAttribute('data-key')
    const timeout = Number(this.el.getAttribute('data-timeout') || '0')
    if (!key || !timeout) return
    this.timer = setTimeout(() => {
      try {
        this.pushEvent('lv:clear-flash', { key })
      } catch (_e) {}
    }, timeout)
  },
  updated() {
    // Re-arm when flash changes
    if (this.timer) clearTimeout(this.timer)
    this.mounted()
  },
  destroyed() {
    if (this.timer) clearTimeout(this.timer)
  }
}

Hooks.CarouselKeys.toggleFullscreen = function() {
  const container = document.getElementById('carousel')
  const overlay = container?.querySelector('.carousel-overlay')
  if (!document.fullscreenElement) {
    container?.requestFullscreen?.()
    container?.classList?.add('is-fullscreen')
    overlay?.classList?.add('hidden')
  } else {
    document.exitFullscreen?.()
    container?.classList?.remove('is-fullscreen')
    overlay?.classList?.remove('hidden')
  }
}

Hooks.CarouselKeys.syncFullscreenClass = function() {
  const container = document.getElementById('carousel')
  const overlay = container?.querySelector('.carousel-overlay')
  if (!container) return
  if (document.fullscreenElement === container) {
    container.classList.add('is-fullscreen')
    overlay?.classList?.add('hidden')
  } else {
    container.classList.remove('is-fullscreen')
    overlay?.classList?.remove('hidden')
  }
}

Hooks.CarouselKeys.isPlaying = function() {
  // Determine playing state by reading the toggle button text ("Pause" when playing)
  // This avoids altering server templates. If button is not found, default to true.
  const btn = this.el.querySelector('button[phx-click="toggle_play"]')
  if (!btn) return true
  const text = (btn.textContent || '').toLowerCase()
  // When playing, button shows "Pause"; when paused, shows "Play"
  return text.includes('pause')
}

Hooks.CarouselKeys.startAutoplay = function() {
  if (this.interval) return
  if (!this.isPlaying()) return
  this.interval = setInterval(() => this.pushEvent("next", {}), 3000)
}

Hooks.CarouselKeys.stopAutoplay = function() {
  if (this.interval) {
    clearInterval(this.interval)
    this.interval = null
  }
}

Hooks.CarouselKeys.syncAutoplay = function() {
  if (this.isPlaying()) {
    this.startAutoplay()
  } else {
    this.stopAutoplay()
  }
}

let liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: Hooks
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket
