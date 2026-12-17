let port;
let creating;
let captured = new Map();
importScripts('automatic.js');

async function ensureAudio() {
  if (creating) return creating;
  if (await chrome.offscreen.hasDocument()) return;
  creating ??= chrome.offscreen.createDocument({
    url: 'audio.html', reasons: ['USER_MEDIA'],
    justification: 'Play the selected tab through its own local volume control.'
  }).finally(() => { creating = null; });
  await creating;
}

function send(message) {
  return chrome.runtime.sendMessage({ target: 'audio', ...message });
}

function showCapture(tabId, enabled) {
  const title = enabled ? 'Stop full tab capture' : 'Use full tab capture in Mixy';
  chrome.action.setBadgeText({ tabId, text: enabled ? 'ON' : '' }).catch(() => {});
  chrome.action.setTitle({ tabId, title }).catch(() => {});
}

function connect() {
  if (port) return;
  const host = chrome.runtime.connectNative('local.mixy.chrome');
  port = host;
  host.onMessage.addListener(({ id, level }) => {
    if (captured.has(id)) {
      captured.get(id).level = level;
      send({ type: 'level', id, level });
    } else if (automatic.has(id)) setPlayers(automatic.get(id), level);
  });
  host.onDisconnect.addListener(() => {
    const reason = chrome.runtime.lastError?.message;
    if (port !== host) return;
    port = null;
    if (reason) console.warn(reason);
    send({ type: 'clear' }).catch(() => {});
    for (const id of captured.keys()) showCapture(id, false);
    for (const tab of automatic.values()) setPlayers(tab, 1);
    captured.clear();
  });
}

chrome.runtime.onMessage.addListener(message => {
  if (message.target !== 'worker') return;
  const next = new Map(message.tabs.map(tab => [tab.id, tab]));
  for (const id of captured.keys()) {
    if (!next.has(id)) showCapture(id, false);
  }
  for (const id of next.keys()) {
    if (captured.has(id)) continue;
    if (automatic.has(id)) setPlayers(automatic.get(id), 1);
    showCapture(id, true);
  }
  captured = next;
  publish();
  if (!captured.size) chrome.offscreen.closeDocument().catch(() => {});
});

chrome.action.onClicked.addListener(async tab => {
  const id = tab.id;
  try {
    if (captured.has(id)) return await send({ type: 'remove', id });
    const streamId = await chrome.tabCapture.getMediaStreamId({ targetTabId: id });
    await ensureAudio();
    connect();
    const result = await send({ type: 'add', id, streamId, title: tab.title });
    if (result?.error || !port) throw Error(result?.error || 'Open Mixy first.');
  } catch (error) {
    console.warn(error);
    await chrome.action.setBadgeText({ tabId: id, text: '!' });
    await chrome.action.setTitle({ tabId: id, title: error.message });
    if (!captured.size && !automatic.size) {
      port?.disconnect();
      port = null;
      chrome.offscreen.closeDocument().catch(() => {});
    }
  }
});

chrome.tabs.onRemoved.addListener(id => {
  if (captured.has(id)) send({ type: 'remove', id });
});
chrome.tabs.onUpdated.addListener((id, info) => {
  if (captured.has(id) && info.title) send({ type: 'title', id, title: info.title });
});
