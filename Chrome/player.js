// Runs in Chrome's isolated world only after this tab has made sound.
(() => {
  if (globalThis.mixyPlayer) {
    globalThis.mixyPlayer();
    return;
  }
  const players = new Set();
  const original = new Map();
  let port, level = 1, lastState;
  function apply(player) {
    if (!original.has(player)) original.set(player, player.volume);
    const value = original.get(player) * level;
    if (player.volume !== value) player.volume = value;
  }

  function restore() {
    for (const [player, volume] of original) {
      if (player.volume === volume * level) player.volume = volume;
    }
    original.clear();
    level = 1;
  }

  function update() {
    for (const player of players) {
      if (!player.isConnected || player.paused || player.ended) {
        players.delete(player);
        if (original.has(player)) {
          const volume = original.get(player);
          original.delete(player);
          if (player.volume === volume * level) player.volume = volume;
        }
      }
    }
    const active = [...players].some(p => !p.muted && (original.get(p) ?? p.volume) > 0);
    if (!port && active) {
      if (!chrome.runtime?.id) return;
      port = chrome.runtime.connect({ name: 'mixy-player' });
      port.onMessage.addListener(message => {
        if (message.level === 1) { restore(); return; }
        level = message.level;
        for (const player of players) apply(player);
      });
      port.onDisconnect.addListener(() => {
        port = undefined;
        lastState = undefined;
        restore();
      });
    }
    if (port && lastState !== active) {
      lastState = active;
      port.postMessage({ active });
    }
  }

  function scan() {
    for (const player of document.querySelectorAll('audio,video')) {
      if (!player.paused && !player.ended) {
        players.add(player);
        if (level !== 1) apply(player);
      }
    }
    update();
  }
  globalThis.mixyPlayer = scan;
  for (const event of ['playing', 'pause', 'ended', 'emptied', 'volumechange']) {
    document.addEventListener(event, e => {
      const player = e.target;
      if (!(player instanceof HTMLMediaElement)) return;
      if (event === 'volumechange' && original.has(player) &&
          player.volume !== original.get(player) * level) {
        original.set(player, player.volume);
        apply(player);
      }
      if (event === 'playing') {
        players.add(player);
        if (level !== 1) apply(player);
      }
      update();
    }, true);
  }
  window.addEventListener('pagehide', () => {
    restore();
    port?.disconnect();
    port = undefined;
    lastState = undefined;
    players.clear();
  });
  scan();
})();
