let port;
let creating;
const attached = new Set();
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

function connect() {
  if (port) return;
  const host = chrome.runtime.connectNative('local.mixy.chrome');
  port = host;
  host.onMessage.addListener(({ id, level }) => {
    if (attached.has(id)) send({ type: 'level', id, level });
    else if (automatic.has(id)) setPlayers(automatic.get(id), level);
  });
  host.onDisconnect.addListener(() => {
    const reason = chrome.runtime.lastError?.message;
    if (port !== host) return;
    port = null;
    if (reason) console.warn(reason);
    send({ type: 'clear' }).catch(() => {});
    for (const tabId of attached) {
      chrome.action.setBadgeText({ tabId, text: '' }).catch(() => {});
    }
    for (const tab of automatic.values()) setPlayers(tab, 1);
    captured = [];
    attached.clear();
  });
}

chrome.runtime.onMessage.addListener(message => {
  if (message.target !== 'worker') return;
  const tabs = message.tabs;
  captured = tabs;
  for (const tabId of attached) {
    if (!tabs.some(tab => tab.id === tabId)) {
      chrome.action.setBadgeText({ tabId, text: '' }).catch(() => {});
      chrome.action.setTitle({ tabId, title: 'Use full tab capture in Mixy' }).catch(() => {});
    }
  }
  attached.clear();
  for (const tab of tabs) {
    if (automatic.has(tab.id)) setPlayers(automatic.get(tab.id), 1);
    attached.add(tab.id);
    chrome.action.setBadgeText({ tabId: tab.id, text: 'ON' });
    chrome.action.setTitle({ tabId: tab.id, title: 'Stop full tab capture' });
  }
  publish();
  if (!tabs.length) {
    chrome.offscreen.closeDocument().catch(() => {});
  }
});

chrome.action.onClicked.addListener(async tab => {
  const id = tab.id;
  try {
    if (attached.has(id)) return await send({ type: 'remove', id });
    const streamId = await chrome.tabCapture.getMediaStreamId({ targetTabId: id });
    await ensureAudio();
    connect();
    const result = await send({ type: 'add', id, streamId, title: tab.title });
    if (result?.error || !port) throw Error(result?.error || 'Open Mixy first.');
  } catch (error) {
    console.warn(error);
    await chrome.action.setBadgeText({ tabId: id, text: '!' });
    await chrome.action.setTitle({ tabId: id, title: error.message });
    if (!attached.size && !automatic.size) {
      port?.disconnect();
      port = null;
      chrome.offscreen.closeDocument().catch(() => {});
    }
  }
});

chrome.tabs.onRemoved.addListener(id => {
  if (attached.has(id)) send({ type: 'remove', id });
});
chrome.tabs.onUpdated.addListener((id, info) => {
  if (attached.has(id) && info.title) send({ type: 'title', id, title: info.title });
});
