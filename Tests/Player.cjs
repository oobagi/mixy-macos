// Run the isolated-world controller against a deterministic media element.
const { readFileSync } = require('node:fs');
const { runInNewContext } = require('node:vm');
const assert = require('node:assert/strict');
const script = readFileSync(require.resolve('../Chrome/player.js'), 'utf8');
class Media {
  volume = 0.8;
  isConnected = true;
  paused = false;
}
const player = new Media();
const events = {};
const states = [];
let change, disconnect;
const port = {
  postMessage: ({ active }) => states.push(active),
  onMessage: { addListener: fn => { change = fn; } },
  onDisconnect: { addListener: fn => { disconnect = fn; } }
};
const world = {
  HTMLMediaElement: Media,
  chrome: { runtime: { id: 'test', connect: () => port } },
  window: { addEventListener() {} },
  document: {
    querySelectorAll: () => [player],
    addEventListener: (name, handler) => { events[name] = handler; }
  }
};
runInNewContext(script, world);
runInNewContext(script, world);
assert.deepEqual(states, [true]);
change({ level: 0.5 });
assert.equal(player.volume, 0.4);
events.volumechange({ target: player });
assert.equal(player.volume, 0.4);
change({ level: 0 });
events.volumechange({ target: player });
assert.equal(player.volume, 0);
assert.deepEqual(states, [true]);
player.paused = true;
events.pause({ target: player });
assert.equal(player.volume, 0.8);
player.paused = false;
events.playing({ target: player });
assert.equal(player.volume, 0);
assert.deepEqual(states, [true, false, true]);
disconnect();
assert.equal(player.volume, 0.8);
console.log('Automatic discovery, gain, mute, pause, resume and disconnect passed.');
