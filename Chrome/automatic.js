// Each playing frame owns one port. One slider controls all frames in its tab.
const automatic = new Map();

function publish() {
  const rows = [...captured.values()];
  for (const [id, tab] of automatic) {
    if (captured.has(id) || ![...tab.frames.values()].some(Boolean)) continue;
    rows.push({ id, title: tab.title, level: tab.level });
  }
  if (rows.length) {
    connect();
    port.postMessage(rows);
  } else if (port) {
    port.disconnect();
    port = null;
  }
}

function setPlayers(tab, level) {
  if (tab.level === level) return;
  tab.level = level;
  for (const frame of tab.frames.keys()) frame.postMessage({ level });
}

chrome.runtime.onConnect.addListener(frame => {
  if (frame.name !== 'mixy-player' || !frame.sender.tab) return;
  const { id, title } = frame.sender.tab;
  const tab = automatic.get(id) ?? { title: (title || 'Chrome tab').slice(0, 160), level: 1, frames: new Map() };
  automatic.set(id, tab);
  tab.frames.set(frame, false);
  frame.onMessage.addListener(({ active }) => {
    tab.frames.set(frame, active);
    if (active && tab.level !== 1) frame.postMessage({ level: tab.level });
    publish();
  });
  frame.onDisconnect.addListener(() => {
    tab.frames.delete(frame);
    if (!tab.frames.size) automatic.delete(id);
    publish();
  });
});

function inspect(tab) {
  if (!tab.audible || tab.incognito || !/^https?:/.test(tab.url || '')) return;
  chrome.scripting.executeScript({
    target: { tabId: tab.id, allFrames: true }, files: ['player.js']
  }).catch(() => {}); // Restricted pages and tabs closed during injection.
}

chrome.tabs.onUpdated.addListener((id, info, tab) => {
  if (info.audible || (info.status === 'complete' && tab.audible)) inspect(tab);
  if (info.title && automatic.has(id)) {
    automatic.get(id).title = info.title.slice(0, 160);
    publish();
  }
});
chrome.tabs.query({ audible: true }).then(tabs => tabs.forEach(inspect));
