const context = new AudioContext();
const channels = new Map();

function publish() {
  const tabs = [...channels.values()].map(({ id, title, level }) => ({ id, title, level }));
  chrome.runtime.sendMessage({ target: 'worker', tabs });
}

function remove(id) {
  const channel = channels.get(id);
  if (!channel) return;
  channels.delete(id);
  channel.source.disconnect();
  channel.gain.disconnect();
  channel.stream.getTracks().forEach(track => track.stop());
  publish();
}

async function handle({ type, id, streamId, title, level }) {
  const channel = channels.get(id);
  if (type === 'add') {
    const stream = await navigator.mediaDevices.getUserMedia({
      audio: { mandatory: { chromeMediaSource: 'tab', chromeMediaSourceId: streamId } },
      video: false
    });
    try {
      await context.resume();
      const source = context.createMediaStreamSource(stream);
      const gain = context.createGain();
      source.connect(gain).connect(context.destination);
      channels.set(id, { id, title: (title || 'Chrome tab').slice(0, 160), level: 1, stream, source, gain });
      stream.getAudioTracks()[0].onended = () => remove(id);
      publish();
    } catch (error) {
      stream.getTracks().forEach(track => track.stop());
      throw error;
    }
  } else if (type === 'remove') {
    remove(id);
  } else if (type === 'clear') {
    for (const key of [...channels.keys()]) remove(key);
  } else if (type === 'title' && channel) {
    channel.title = title.slice(0, 160);
    publish();
  } else if (type === 'level' && channel && Number.isFinite(level)) {
    channel.level = Math.max(0, Math.min(1, level));
    channel.gain.gain.setTargetAtTime(channel.level, context.currentTime, 0.008);
  }
}

chrome.runtime.onMessage.addListener((message, sender, reply) => {
  if (message.target !== 'audio') return;
  handle(message).then(() => reply({ ok: true }), error => reply({ error: error.message }));
  return true;
});
