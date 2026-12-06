const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// The playback status script lives in WebModel.swift as a Swift multi-line string. Read it from there
// so the test checks the shipped script (QF-021).
function playbackStatusSource() {
  const swift = fs.readFileSync(path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'WebModel.swift'), 'utf8');
  const marker = 'private static let playbackStatusSource = """\n';
  const start = swift.indexOf(marker);
  assert.notEqual(start, -1, 'playbackStatusSource not found');
  const bodyStart = start + marker.length;
  const end = swift.indexOf('\n    """', bodyStart);
  return swift.slice(bodyStart, end)
    .split('\n').map(line => line.replace(/^    /, '')).join('\n')
    .replace(/\\\\/g, '\\');
}

const SOURCE = playbackStatusSource();

// Runs the script on `url` and returns the metadata sent with the first playing event.
function firstMetadata({ url, title, session }) {
  const dom = new JSDOM(`<!doctype html><html><head><title>${title}</title></head><body><video></video></body></html>`, {
    url, runScripts: 'outside-only'
  });
  const w = dom.window;
  const messages = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage: m => messages.push(m) } } };
  if (session) Object.defineProperty(w.navigator, 'mediaSession', { value: { metadata: session }, configurable: true });
  w.eval(SOURCE);
  w.document.querySelector('video').dispatchEvent(new w.Event('playing'));
  const sent = messages.find(m => m.metadata);
  dom.window.close();
  return sent ? sent.metadata : null;
}

test('YouTube Music takes the track from the Media Session, not the platform title', () => {
  const meta = firstMetadata({
    url: 'https://music.youtube.com/watch?v=abc', title: 'YouTube Music',
    session: { title: 'Quiet', artist: 'Feeder', artwork: [{ src: 'https://img.example/s.jpg' }, { src: 'https://img.example/l.jpg' }] }
  });
  assert.equal(meta.title, 'Quiet');
  assert.equal(meta.creator, 'Feeder');
  assert.equal(meta.thumbnail, 'https://img.example/l.jpg', 'the largest artwork is used');
});

test('without a Media Session, YouTube Music falls back to the page metadata', () => {
  const meta = firstMetadata({ url: 'https://music.youtube.com/watch?v=abc', title: 'Quiet - YouTube Music' });
  assert.equal(meta.title, 'Quiet - YouTube Music');
});

test('other sites keep the page metadata even when a Media Session exists', () => {
  const meta = firstMetadata({
    url: 'https://www.example.com/watch?v=abc', title: 'Page title',
    session: { title: 'Session title', artist: 'Session artist', artwork: [{ src: 'https://img.example/l.jpg' }] }
  });
  assert.equal(meta.title, 'Page title');
  assert.equal(meta.creator, '');
});

test('YouTube Music sends the Media Session album, trimmed', () => {
  const meta = firstMetadata({
    url: 'https://music.youtube.com/watch?v=abc', title: 'YouTube Music',
    session: { title: 'Quiet', artist: 'Feeder', album: '  Comfort in Sound  ', artwork: [{ src: 'https://img.example/l.jpg' }] }
  });
  assert.equal(meta.album, 'Comfort in Sound');
});

test('a Media Session without an album sends an empty album, not a placeholder', () => {
  const meta = firstMetadata({
    url: 'https://music.youtube.com/watch?v=abc', title: 'YouTube Music',
    session: { title: 'Quiet', artist: 'Feeder', artwork: [] }
  });
  assert.equal(meta.album, '');
});

test('other sites never send an album, even when a Media Session has one', () => {
  const meta = firstMetadata({
    url: 'https://www.example.com/watch?v=abc', title: 'Page title',
    session: { title: 'Session title', album: 'Should not leak' }
  });
  assert.equal(meta.album, '');
});
