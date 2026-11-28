// Guest Web Player client: guest token, HLS playback, WebSocket score and chat, guest cart staging and progressive sign-in
(function () {
  const $ = (id) => document.getElementById(id);
  const storage = window.sessionStorage;
  const route = parseRoute(window.location.pathname);
  const state = { guestToken: null, memberToken: storage.getItem("nascon.member"), view: null, roomId: null, seen: new Set(), pending: null };

  function parseRoute(path) {
    const parts = path.split("/").filter(Boolean);
    if (parts[1] === "matches") return { kind: "match", id: parts[2], mode: parts[3] || "live" };
    if (parts[1] === "costream") return { kind: "costream", id: parts[2] };
    if (parts[1] === "players") return { kind: "player", id: parts[2] };
    if (parts[1] === "clubs") return { kind: "club", id: parts[2] };
    return { kind: "match", id: "match-m1", mode: "live" };
  }

  async function api(path, options = {}) {
    const token = options.anonymous ? null : options.member ? state.memberToken : state.guestToken;
    const headers = { "Content-Type": "application/json" };
    if (token) headers.Authorization = `Bearer ${token}`;
    const response = await fetch(path, { method: options.method || "GET", headers, body: options.body ? JSON.stringify(options.body) : undefined });
    const data = await response.json().catch(() => ({}));
    return { ok: response.ok, status: response.status, data };
  }

  function socketUrl(path) {
    return `${window.location.protocol === "https:" ? "wss" : "ws"}://${window.location.host}${path}`;
  }

  function connect(path, onMessage) {
    const socket = new WebSocket(socketUrl(path));
    socket.onmessage = (event) => onMessage(JSON.parse(event.data));
    socket.onclose = () => setTimeout(() => connect(path, onMessage), 1500);
  }

  async function ensureGuestToken() {
    state.guestToken = storage.getItem("nascon.guest");
    if (state.guestToken) return;
    const issued = await api("/api/v1/guest/token", { method: "POST", body: {} });
    state.guestToken = issued.data.guest_token;
    storage.setItem("nascon.guest", state.guestToken);
  }

  function formatPrice(minor) {
    return `PKR ${(minor / 100).toLocaleString("en-PK")}`;
  }

  function setFeedback(id, text, tone) {
    const node = $(id);
    node.textContent = text;
    node.className = `hint${tone ? ` ${tone}` : ""}`;
  }

  function renderScore(score) {
    $("live-score-banner").textContent = score.score_text;
    const live = score.status === "in_progress";
    $("status-pill").textContent = live ? "LIVE" : score.status.replace("_", " ").toUpperCase();
    $("status-pill").className = `live-pill${live ? "" : " idle"}`;
  }

  function attachVideo(url) {
    const video = $("video");
    if (!url) return;
    const ready = () => ($("player-offline").hidden = true);
    video.addEventListener("playing", ready);
    if (video.canPlayType("application/vnd.apple.mpegurl")) video.src = url;
    else if (window.Hls && window.Hls.isSupported()) {
      const hls = new window.Hls({ lowLatencyMode: true });
      hls.loadSource(url);
      hls.attachMedia(video);
    }
    video.play().catch(() => undefined);
  }

  function renderMerch(merch) {
    if (!merch) {
      $("merch-title").textContent = "No item pinned yet";
      $("add-to-guest-cart-btn").disabled = true;
      return;
    }
    $("merch-title").textContent = merch.name;
    const select = $("merch-size");
    select.innerHTML = "";
    for (const variant of merch.variants) {
      const option = document.createElement("option");
      option.value = variant.variant_id;
      option.textContent = `${variant.size}${variant.stock > 0 ? "" : " (sold out)"}`;
      option.disabled = variant.stock <= 0;
      select.appendChild(option);
    }
    const first = merch.variants.find((variant) => variant.stock > 0) || merch.variants[0];
    select.value = first.variant_id;
    $("merch-price").textContent = formatPrice(first.price_minor);
  }

  function appendChat(message) {
    if (!message || state.seen.has(message.message_id)) return;
    state.seen.add(message.message_id);
    const list = $("chat-message-list");
    list.querySelector(".empty")?.remove();
    const item = document.createElement("li");
    const sender = document.createElement("span");
    sender.className = "sender";
    sender.textContent = message.sender;
    item.appendChild(sender);
    item.appendChild(document.createTextNode(message.text));
    list.appendChild(item);
    list.scrollTop = list.scrollHeight;
  }

  async function loadChat(roomId) {
    state.roomId = roomId;
    const history = await api(`/api/v1/chat/${encodeURIComponent(roomId)}`);
    const messages = history.data.messages || [];
    if (messages.length === 0) $("chat-message-list").innerHTML = '<li class="empty">No messages yet — be the first.</li>';
    messages.forEach(appendChat);
    connect(`/ws/chat/${encodeURIComponent(roomId)}`, (payload) => payload.type === "chat_message" && appendChat(payload));
  }

  async function loadMatch() {
    const view = await api(`/api/v1/guest/matches/${encodeURIComponent(route.id)}`);
    if (!view.ok) {
      $("match-title").textContent = "Match not found";
      return;
    }
    state.view = view.data;
    $("home-name").textContent = view.data.home.name;
    $("away-name").textContent = view.data.away.name;
    $("match-title").textContent = `${view.data.home.name} vs ${view.data.away.name}`;
    $("match-meta").textContent = route.mode === "notice" ? `This match is ${view.data.status}.` : route.mode === "vod" ? "Full-time — replay" : route.mode === "preview" ? "Kick-off soon" : "Live now";
    renderScore(view.data);
    renderMerch(view.data.pinned_merch);
    attachVideo(view.data.playback_url);
    connect(`/ws/matches/${encodeURIComponent(route.id)}`, (message) => message.type === "score" && renderScore(message));
    await loadChat(view.data.chat_room_id);
  }

  async function loadCostream() {
    const view = await api(`/api/v1/guest/costream/${encodeURIComponent(route.id)}`);
    $("match-title").textContent = view.ok ? `Co-stream · ${view.data.layout.replace("_", " ")}` : "Co-stream not started";
    $("home-name").textContent = "Co-stream";
    $("away-name").textContent = view.ok ? `${view.data.participant_count} live` : "";
    $("live-score-banner").textContent = view.ok ? view.data.status.toUpperCase() : "OFFLINE";
    if (view.ok) {
      $("match-meta").textContent = `Host: ${view.data.active_host ?? "—"}`;
      renderMerch(view.data.pinned_merch);
      attachVideo(view.data.playback_url);
    }
    await loadChat(`chat-${route.id}`);
  }

  async function loadProfile(kind) {
    const view = await api(`/api/v1/guest/${kind === "player" ? "players" : "clubs"}/${encodeURIComponent(route.id)}`);
    $("match-title").textContent = view.ok ? view.data.name : "Not found";
    $("match-meta").textContent = view.ok
      ? kind === "player"
        ? `${view.data.position.toUpperCase()} · ${view.data.club_name} · ${view.data.followers} followers`
        : `${view.data.venue ?? ""} · ${view.data.players.length} registered players`
      : "";
    $("offline-title").textContent = view.ok ? view.data.name : "Not found";
    await loadChat(`chat-${route.id}`);
  }

  async function refreshCart() {
    const cart = await api("/api/v1/guest/cart");
    if (cart.ok) $("guest-cart-count").textContent = String(cart.data.total_items);
  }

  async function addToCart() {
    const button = $("add-to-guest-cart-btn");
    button.disabled = true;
    const result = await api("/api/v1/guest/cart", { method: "POST", body: { variant_id: $("merch-size").value, quantity: 1 } });
    button.disabled = false;
    if (result.ok) {
      $("guest-cart-count").textContent = String(result.data.total_items);
      setFeedback("cart-feedback", "Added to your cart. No account needed until checkout.", "ok");
    } else setFeedback("cart-feedback", result.data.error?.message || "Could not add the item. Try again.", "error");
  }

  function openAuth(action, reason) {
    state.pending = action;
    storage.setItem("nascon.resume", String($("video").currentTime || 0));
    $("auth-reason").textContent = reason;
    $("auth-error").textContent = "";
    $("progressive-auth-modal").hidden = false;
    $("auth-email").focus();
  }

  function closeAuth() {
    $("progressive-auth-modal").hidden = true;
    const resume = Number(storage.getItem("nascon.resume") || 0);
    if (resume > 0) $("video").currentTime = resume;
    $(state.pending?.type === "chat" ? "chat-input" : "checkout-btn").focus();
  }

  async function sendChat(text) {
    const result = await api("/api/v1/chat", { method: "POST", member: Boolean(state.memberToken), body: { chat_room_id: state.roomId, text } });
    if (result.status === 403 && result.data.error?.code === "GUEST_WRITE_FORBIDDEN") {
      openAuth({ type: "chat", text }, "Sign in to send your message. Your guest cart stays with you.");
      return false;
    }
    if (!result.ok) {
      setFeedback("chat-feedback", result.data.error?.message || "Message not sent.", "error");
      return false;
    }
    if (result.data.message) appendChat(result.data.message);
    if (result.data.blocked) setFeedback("chat-feedback", "Message blocked by chat moderation (flooding).", "error");
    else setFeedback("chat-feedback", "");
    return true;
  }

  async function signIn(event) {
    event.preventDefault();
    const submit = $("auth-submit");
    submit.disabled = true;
    const login = await api("/api/v1/auth/login", { method: "POST", anonymous: true, body: { email: $("auth-email").value.trim(), password: $("auth-password").value } });
    if (!login.ok) {
      submit.disabled = false;
      $("auth-error").textContent = "Email or password is incorrect.";
      return;
    }
    state.memberToken = login.data.token;
    storage.setItem("nascon.member", state.memberToken);
    const merged = await api("/api/v1/cart/merge", { method: "POST", member: true, body: { guest_token: state.guestToken } });
    submit.disabled = false;
    $("viewer-state").textContent = `Signed in as ${login.data.user.display_name}`;
    if (merged.ok) {
      $("guest-cart-count").textContent = String(merged.data.active_cart.total_items);
      setFeedback("cart-feedback", "Your guest cart is now saved to your account.", "ok");
    }
    const pending = state.pending;
    closeAuth();
    if (pending?.type === "chat" && (await sendChat(pending.text))) $("chat-input").value = "";
  }

  function wireControls() {
    const video = $("video");
    $("play-toggle").addEventListener("click", () => {
      if (video.paused) video.play().catch(() => undefined);
      else video.pause();
    });
    video.addEventListener("play", () => {
      $("play-toggle").textContent = "Pause";
      $("play-toggle").setAttribute("aria-label", "Pause video");
    });
    video.addEventListener("pause", () => {
      $("play-toggle").textContent = "Play";
      $("play-toggle").setAttribute("aria-label", "Play video");
    });
    $("mute-toggle").addEventListener("click", () => {
      video.muted = !video.muted;
      $("mute-toggle").textContent = video.muted ? "Unmute" : "Mute";
      $("mute-toggle").setAttribute("aria-label", video.muted ? "Unmute video" : "Mute video");
    });
    $("fullscreen-toggle").addEventListener("click", () => $("guest-video-player").requestFullscreen?.());
    $("merch-size").addEventListener("change", () => {
      const variant = state.view?.pinned_merch?.variants.find((item) => item.variant_id === $("merch-size").value);
      if (variant) $("merch-price").textContent = formatPrice(variant.price_minor);
    });
    $("add-to-guest-cart-btn").addEventListener("click", addToCart);
    $("checkout-btn").addEventListener("click", () => {
      if (state.memberToken) setFeedback("cart-feedback", "Your cart is saved — finish checkout in the ArenaOS app.", "ok");
      else openAuth({ type: "checkout" }, "Sign in to check out. Everything in your guest cart moves to your account.");
    });
    $("chat-form").addEventListener("submit", async (event) => {
      event.preventDefault();
      const text = $("chat-input").value.trim();
      if (!text) {
        setFeedback("chat-feedback", "Type a message first.", "error");
        return;
      }
      $("chat-send-btn").disabled = true;
      if (await sendChat(text)) $("chat-input").value = "";
      $("chat-send-btn").disabled = false;
    });
    $("auth-form").addEventListener("submit", signIn);
    $("auth-cancel").addEventListener("click", closeAuth);
    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape" && !$("progressive-auth-modal").hidden) closeAuth();
    });
  }

  async function start() {
    wireControls();
    await ensureGuestToken();
    await refreshCart();
    if (state.memberToken) $("viewer-state").textContent = "Signed in";
    if (route.kind === "match") await loadMatch();
    else if (route.kind === "costream") await loadCostream();
    else await loadProfile(route.kind);
  }

  start().catch(() => setFeedback("chat-feedback", "Connection problem — retrying shortly.", "error"));
})();
