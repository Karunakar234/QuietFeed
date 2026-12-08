const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

// Captured on YouTube Music's ☰ guide (simulator, 2026-12-07, signed out): each entry is a
// ytmusic-guide-entry-renderer with its label in yt-formatted-string.title. The same renderer
// fills the landscape rail (#mini-guide). Upgrade appears there when signed in (not seen here).
function entry(id, label) {
  return `<ytmusic-guide-entry-renderer id="${id}"><tp-yt-paper-item>
    <yt-icon></yt-icon><div class="title-column"><div class="title-group">
    <yt-formatted-string class="title">${label}</yt-formatted-string></div></div>
  </tp-yt-paper-item></ytmusic-guide-entry-renderer>`;
}

test('YouTube Music: Open App and Upgrade guide entries are hidden, the tabs stay', async () => {
  const page = load({
    url: 'https://music.youtube.com/',
    html: `<tp-yt-app-drawer id="guide"><div id="items">
      ${entry('home', 'Home')}${entry('explore', 'Explore')}${entry('library', 'Library')}
      ${entry('open-app', 'Open App')}${entry('upgrade', 'Upgrade')}
    </div></tp-yt-app-drawer>
    <ytmusic-pivot-bar-renderer>
      <ytmusic-pivot-bar-item-renderer id="pivot-home">Home</ytmusic-pivot-bar-item-renderer>
      <ytmusic-pivot-bar-item-renderer id="pivot-upgrade">Upgrade</ytmusic-pivot-bar-item-renderer>
    </ytmusic-pivot-bar-renderer>`,
    rules: defaultRules('youtube_music')
  });
  await tick();
  const hidden = (id) => page.document.getElementById(id).hasAttribute('data-stillfeed-hidden');
  assert.ok(hidden('open-app'));
  assert.ok(hidden('upgrade'));
  assert.ok(hidden('pivot-upgrade'));
  for (const id of ['home', 'explore', 'library', 'pivot-home']) assert.ok(!hidden(id), id);
  page.close();
});

test('YouTube Music: an entry that only mentions an upgrade is kept', async () => {
  const page = load({
    url: 'https://music.youtube.com/',
    html: entry('playlist', 'Upgrade your mood'),
    rules: defaultRules('youtube_music')
  });
  await tick();
  assert.ok(!page.document.getElementById('playlist').hasAttribute('data-stillfeed-hidden'));
  page.close();
});
