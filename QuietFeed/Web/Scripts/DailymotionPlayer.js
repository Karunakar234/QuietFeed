// Dailymotion playback bridge. Dailymotion's video plays in a cross-origin player frame
// (geo.dailymotion.com), so PlaybackStatus.js finds no media in the main document. The main frame does
// expose Dailymotion's documented Player SDK as `window.dailymotion`. This script listens to that SDK and
// reports content progress through the same `playbackStatus` message, so history and Continue Watching work.
//
// Rules:
// - Ad time is never reported as watch position. While an ad plays, nothing is sent.
// - Only status, position and duration are sent: no titles, IDs, URLs or page text.
// - The page's player is never controlled or changed here; this script only listens.
(() => {
  if (window.__quietfeedDailymotionPlayer) return;
  if (location.protocol !== 'https:' || !/(^|\.)dailymotion\.com$/.test(location.hostname)) return;
  const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.stillfeed;
  if (!handler) return;

  const PROGRESS_INTERVAL = 5000;
  const POLL_INTERVAL = 1000;
  const ATTACHED_INTERVAL = 5000;
  const attached = new WeakSet();
  const bridge = { ad: false, lastProgress: 0, players: 0 };
  Object.defineProperty(window, '__quietfeedDailymotionPlayer', { value: bridge, configurable: false });

  const finite = (value) => (typeof value === 'number' && isFinite(value) ? value : 0);

  function send(status, state, progress) {
    if (!state || bridge.ad || state.adIsPlaying === true) return;
    if (progress) {
      const now = Date.now();
      if (now - bridge.lastProgress < PROGRESS_INTERVAL) return;
      bridge.lastProgress = now;
    }
    const duration = finite(state.videoDuration) > 0 ? state.videoDuration : 0;
    const time = Math.max(0, finite(state.videoTime));
    try {
      handler.postMessage({
        type: 'playbackStatus',
        status,
        position: duration ? Math.min(time, duration) : time,
        duration,
        // Buffering keeps the intent to play; everything else that is not playing counts as paused.
        paused: !(status === 'playing' || status === 'buffering'),
        airPlayVideoAvailable: false,
        airPlayVideoRouted: false,
        errorCode: 0,
        metadata: null
      });
    } catch (_) {}
  }

  function attach(player, events) {
    if (!player || typeof player.on !== 'function' || attached.has(player)) return;
    attached.add(player);
    bridge.players += 1;
    const on = (name, callback) => {
      if (events[name]) player.on(events[name], (state) => { try { callback(state || {}); } catch (_) {} });
    };
    on('AD_START', () => { bridge.ad = true; });
    // An ad that ends or fails hands back to content; the next content event reports it.
    on('AD_END', () => { bridge.ad = false; });
    on('AD_ERROR', () => { bridge.ad = false; });
    on('VIDEO_START', (state) => { bridge.lastProgress = 0; send('playing', state); });
    on('VIDEO_PLAYING', (state) => send('playing', state));
    on('VIDEO_PAUSE', (state) => send('paused', state));
    on('VIDEO_TIMECHANGE', (state) => send(state.playerIsPlaying === false ? 'paused' : 'playing', state, true));
    on('VIDEO_END', (state) => { bridge.lastProgress = 0; send('ended', state); });
    on('PLAYER_ERROR', (state) => send('error', state));
  }

  // The SDK arrives with the page's own player script and can create a new player after in-page navigation.
  async function scan() {
    const sdk = window.dailymotion;
    if (!sdk || typeof sdk.getAllPlayers !== 'function' || !sdk.events) return;
    try {
      // The live SDK returns an array of promises, one per player (seen 2026-12-31); plain players also work.
      const players = await sdk.getAllPlayers();
      for (const entry of players || []) {
        try { attach(await entry, sdk.events); } catch (_) {}
      }
    } catch (_) {}
  }
  // Not gated on visibility: a minimized or background web view still plays and must keep reporting.
  // Scans are cheap (no network); they slow down once a player is attached.
  let scanning = false;
  async function loop() {
    if (!scanning) {
      scanning = true;
      await scan();
      scanning = false;
    }
    setTimeout(loop, bridge.players ? ATTACHED_INTERVAL : POLL_INTERVAL);
  }
  loop();
})();
