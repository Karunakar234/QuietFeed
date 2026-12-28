// Approved channels: on www/m.youtube.com only videos from a parent's channels play or are listed.
// Loaded by WebModel as `(<this file>)(<options JSON>)`, options = {enabled, channels: [{id?, handle?}]}.
//
// Playback fails closed. A video page stays covered, and its media paused, until YouTube's own player
// response names a channel id for THAT video id and the channel is on the list. Player responses carry their
// video id, so one left over from the previous page can never vouch for the next. Channel names are never
// compared: anyone can copy a name.
//
// Limit: this runs in the page's own world because it needs the player's globals. Code running in the page
// could undo it. It holds against using the site, not against a hostile youtube.com, so the app never
// treats a message from here as anything more than a request to ask the parent.
((options) => {
  'use strict';
  if (location.protocol !== 'https:' || !/^(www\.|m\.)?youtube\.com$/.test(location.hostname)) return;
  if (window.__quietfeedApprovedChannels) { window.__quietfeedApprovedChannels.configure(options); return; }
  if (!options || options.enabled !== true) return;

  const WAIT = 5000;             // how long a page may stay "checking" before the card says so
  const SCAN_DELAY = 120;        // one pass per batch of page changes
  const MAX_HIDDEN_RUN = 150;    // stop endless loading after this many cards with nothing to show
  const OK = 'data-qf-approved-ok', HIDE = 'data-qf-approved-hide', PAGE = 'data-qf-approved', STOP = 'data-qf-approved-stop';
  const CARDS = 'ytm-rich-item-renderer,ytm-media-item,ytm-video-with-context-renderer,ytm-compact-video-renderer,' +
    'ytm-playlist-renderer,ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2,yt-lockup-view-model,' +
    'ytd-rich-grid-media,ytd-reel-item-renderer';
  // Any video link counts, so a card type this list doesn't know still loses its link.
  const LINKS = 'a[href*="/watch?"],a[href*="/shorts/"],a[href*="/live/"],a[href*="/embed/"],a[href*="/playlist?"]';
  const CHANNEL_LINKS = 'a[href*="/@"],a[href*="/channel/"]';
  const PLAYER = '#movie_player,.html5-video-player';
  const PREVIEW = 'ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,' + CARDS;
  const API = /\/youtubei\/v1\/(player|next|browse|search|get_watch|reel)(\?|\/|$)/;
  const CHANNEL_ID = /^UC[A-Za-z0-9_-]{22}$/, HANDLE = /^[a-z0-9._-]{3,30}$/, VIDEO_ID = /^[A-Za-z0-9_-]{1,64}$/;

  let enabled = false, approved = [];
  let href = '', page = { kind: 'list' }, navigatedAt = 0, seen = new Map();
  let scanTimer = null, tickTimer = null, observer = null;
  let lastOK = 0, cardsAtLastOK = 0;
  let host = null, shown = '', note = null;
  let initialData = null, initialPlayer = null;
  const owners = new Map();      // video id -> channel, from player responses only
  const listed = new Map();      // video id -> [channel], from feed data; decides cards, never playback
  const handleOf = new Map(), idOf = new Map();
  const held = new Map();        // media that wants to play while its page is still being checked
  const loose = new Set();       // media played without being in the document, where events don't bubble

  // MARK: Channels

  const cleanID = (value) => typeof value === 'string' && CHANNEL_ID.test(value) ? value : null;
  const cleanHandle = (value) => {
    if (typeof value !== 'string') return null;
    const handle = value.replace(/^@/, '').toLowerCase();
    return HANDLE.test(handle) ? handle : null;
  };
  function remember(map, key, value) {
    map.delete(key);
    map.set(key, value);
    if (map.size > 4000) map.delete(map.keys().next().value);
  }
  function pair(id, handle) {
    if (!id || !handle || handleOf.get(id) === handle) return;
    remember(handleOf, id, handle);
    remember(idOf, handle, id);
  }
  function linkURL(value) {
    try {
      const url = new URL(value, location.origin);
      return /^(www\.|m\.)?youtube\.com$/.test(url.hostname) ? url : null;
    } catch (e) { return null; }
  }
  function channelFrom(value) {
    const url = linkURL(value);
    if (!url) return null;
    const parts = url.pathname.split('/');
    if (parts[1] === 'channel') { const id = cleanID(parts[2]); return id && { id, handle: null }; }
    let first = parts[1] || '';
    try { first = decodeURIComponent(first); } catch (e) { return null; }
    const handle = first[0] === '@' ? cleanHandle(first) : null;
    return handle && { id: null, handle };
  }
  const complete = (channel) => channel && {
    id: channel.id || idOf.get(channel.handle) || null,
    handle: channel.handle || handleOf.get(channel.id) || null
  };
  // An id is the stronger fact: a handle can move to another channel, so it only decides when either side has no id.
  const matches = (entry, channel) => entry.id && channel.id ? entry.id === channel.id :
    !!(entry.handle && entry.handle === channel.handle);
  const isApproved = (channel) => {
    const full = complete(channel);
    return !!full && approved.some((entry) => matches(entry, full));
  };
  // Some entry can't be compared yet, such as a handle-only entry against a channel known only by id.
  const isOpenQuestion = (channel) => {
    const full = complete(channel);
    return !!full && approved.some((e) => !(e.id && full.id) && !(e.handle && full.handle));
  };

  // MARK: What the page's own data says

  function channelsIn(value) {
    const found = [], stack = [value];
    let budget = 3000;
    while (stack.length && budget-- > 0) {
      const node = stack.pop();
      if (!node || typeof node !== 'object') continue;
      if (node.browseEndpoint) {
        const id = cleanID(node.browseEndpoint.browseId);
        if (id && !found.some((c) => c.id === id)) {
          found.push({ id, handle: (channelFrom(node.browseEndpoint.canonicalBaseUrl || '') || {}).handle || null });
        }
      }
      for (const key in node) if (typeof node[key] === 'object') stack.push(node[key]);
    }
    return found;
  }
  function learnPlayer(response) {
    const details = response && response.videoDetails;
    if (!details || typeof details !== 'object') return;
    const id = cleanID(details.channelId);
    if (!id || typeof details.videoId !== 'string' || !VIDEO_ID.test(details.videoId)) return;
    const format = response.microformat && response.microformat.playerMicroformatRenderer;
    if (format && (!format.externalChannelId || format.externalChannelId === id)) {
      pair(id, (channelFrom(format.ownerProfileUrl || '') || {}).handle);
    }
    remember(owners, details.videoId, { id, handle: null });
  }
  function learn(data) {
    const stack = [data];
    let budget = 200000;
    while (stack.length && budget-- > 0) {
      const node = stack.pop();
      if (!node || typeof node !== 'object') continue;
      if (!Array.isArray(node)) {
        if (node.videoDetails) learnPlayer(node);
        if (node.browseEndpoint) {
          pair(cleanID(node.browseEndpoint.browseId), (channelFrom(node.browseEndpoint.canonicalBaseUrl || '') || {}).handle);
        }
        if (node.channelMetadataRenderer) {
          const meta = node.channelMetadataRenderer;
          pair(cleanID(meta.externalId), (channelFrom(meta.vanityChannelUrl || '') || {}).handle);
        }
        const video = typeof node.videoId === 'string' ? node.videoId : typeof node.contentId === 'string' ? node.contentId : null;
        const byline = video && VIDEO_ID.test(video) &&
          (node.shortBylineText || node.longBylineText || node.ownerText || (node.contentId ? node.metadata : null));
        if (byline) {
          const channels = channelsIn(byline);
          if (channels.length) remember(listed, video, channels);
        }
      }
      for (const key in node) if (typeof node[key] === 'object') stack.push(node[key]);
    }
  }
  function players() { return Array.from(document.querySelectorAll(PLAYER)); }
  function readPage() {
    try {
      const player = window.ytInitialPlayerResponse;
      if (player && player !== initialPlayer) { initialPlayer = player; learnPlayer(player); }
      let data = window.ytInitialData;
      if (data && data !== initialData) {
        initialData = data;
        if (typeof data === 'string') data = JSON.parse(data);
        learn(data);
      }
    } catch (e) { /* unreadable data leaves the page unidentified, which stays covered */ }
    for (const player of players()) {
      try { if (typeof player.getPlayerResponse === 'function') learnPlayer(player.getPlayerResponse()); } catch (e) { /* not ready */ }
    }
  }
  function playingID(player) {
    if (!player) return null;
    try {
      const data = typeof player.getVideoData === 'function' && player.getVideoData();
      if (data && typeof data.video_id === 'string' && data.video_id) return data.video_id;
    } catch (e) { /* not ready */ }
    try {
      const response = typeof player.getPlayerResponse === 'function' && player.getPlayerResponse();
      if (response && response.videoDetails && response.videoDetails.videoId) return response.videoDetails.videoId;
    } catch (e) { /* not ready */ }
    return null;
  }
  const showsAd = (player) => !!player && player.matches('.ad-showing,.ad-interrupting');
  const mainPlayer = () => players().find((player) => !player.closest(PREVIEW)) || null;

  // MARK: Verdicts: 'ok', 'pending' or 'blocked'

  function classify() {
    const parts = location.pathname.split('/'), first = parts[1] || '';
    const video = (id) => ({ kind: 'video', id: id && VIDEO_ID.test(id) ? id : null });
    if (first === 'watch') return video(new URLSearchParams(location.search).get('v') || parts[2]);
    if (['shorts', 'live', 'embed', 'v', 'e'].includes(first) && parts[2]) return video(parts[2]);
    // These play something without naming the video in the address.
    if (['clip', 'embed', 'tv', 'watch_videos'].includes(first)) return video(null);
    if (first[0] === '@' || first.slice(0, 3) === '%40' || ['channel', 'c', 'user'].includes(first)) {
      const tab = parts[first === 'channel' || first === 'c' || first === 'user' ? 3 : 2] || '';
      return { kind: 'channel', channel: channelFrom(location.href), uploads: ['videos', 'shorts', 'streams'].includes(tab) };
    }
    return { kind: 'list' };
  }
  function settle(key, channel) {
    if (channel && isApproved(channel)) return 'ok';
    if (channel && !isOpenQuestion(channel)) return 'blocked';
    if (!seen.has(key)) seen.set(key, Date.now());
    return Date.now() - seen.get(key) < WAIT ? 'pending' : 'blocked';
  }
  const videoVerdict = (id) => id ? settle('v:' + id, owners.get(id)) : settle('v:', null);

  /** The page's verdict and the channel it is about. */
  function pageVerdict() {
    if (page.kind === 'channel') {
      return { verdict: page.channel ? settle('c:' + (page.channel.id || page.channel.handle), page.channel) : 'blocked', channel: page.channel };
    }
    if (page.kind !== 'video') return { verdict: 'ok', channel: null };
    const player = mainPlayer(), playing = playingID(player), id = page.id || playing;
    const verdict = videoVerdict(id);
    if (verdict !== 'ok' || !playing || playing === id || showsAd(player)) return { verdict, channel: owners.get(id) || null };
    // The address names one video but the player holds another: judge what would actually play. Just after a
    // navigation the player may simply not have caught up.
    const other = videoVerdict(playing);
    return { verdict: other === 'blocked' && Date.now() - navigatedAt < WAIT ? 'pending' : other, channel: owners.get(playing) || null };
  }
  function mediaVerdict(media) {
    const preview = media.closest(PREVIEW);
    const player = media.closest(PLAYER) || (preview ? null : mainPlayer());
    const playing = playingID(player);
    if (page.kind === 'video' && !preview) return pageVerdict().verdict;
    // Elsewhere (mini player, trailers, previews in lists) only a player that names its video can play.
    return playing ? videoVerdict(playing) : 'blocked';
  }

  // MARK: Holding playback

  const nativePlay = HTMLMediaElement.prototype.play;
  function hold(media, waiter) {
    const waiting = held.get(media) || [];
    if (waiter) waiting.push(waiter);
    held.set(media, waiting);
  }
  function refuse(waiting) {
    for (const waiter of waiting) waiter.reject(new DOMException('This channel is not on the approved list.', 'NotAllowedError'));
  }
  function start(media, waiting) {
    let result;
    try { result = nativePlay.call(media); } catch (error) { result = Promise.reject(error); }
    Promise.resolve(result).then((v) => waiting.forEach((w) => w.resolve(v)), (e) => waiting.forEach((w) => w.reject(e)));
  }
  function check(media) {
    if (!enabled || !(media instanceof HTMLMediaElement)) return;
    refresh();
    const verdict = mediaVerdict(media);
    if (verdict === 'ok') return;
    if (verdict === 'pending') hold(media);
    media.pause();
    schedule();
  }
  HTMLMediaElement.prototype.play = function () {
    if (!enabled) return nativePlay.apply(this, arguments);
    refresh();
    if (!this.isConnected && !loose.has(this)) {
      loose.add(this);
      for (const name of ['playing', 'timeupdate']) this.addEventListener(name, () => check(this));
    }
    const verdict = mediaVerdict(this);
    if (verdict === 'ok') return nativePlay.apply(this, arguments);
    schedule();
    if (verdict === 'blocked') return Promise.reject(new DOMException('This channel is not on the approved list.', 'NotAllowedError'));
    return new Promise((resolve, reject) => hold(this, { resolve, reject }));
  };
  for (const name of ['play', 'playing', 'timeupdate', 'loadeddata']) {
    document.addEventListener(name, (event) => {
      if (name !== 'loadeddata' || !event.target.paused) check(event.target);
    }, true);
  }
  function enforce(verdict) {
    for (const media of loose) if (media.paused && !held.has(media)) loose.delete(media);
    for (const media of [...document.querySelectorAll('video,audio'), ...loose]) {
      const now = mediaVerdict(media);
      if (now !== 'ok' && !media.paused) {
        if (now === 'pending') hold(media);
        media.pause();
      }
    }
    for (const [media, waiting] of held) {
      const now = mediaVerdict(media);
      if (now === 'pending') continue;
      held.delete(media);
      if (now === 'ok') start(media, waiting); else refuse(waiting);
    }
    if (verdict !== 'blocked') return;
    // A native or element full screen would keep the card out of sight behind a frozen frame.
    for (const video of document.querySelectorAll('video')) {
      try { if (video.webkitDisplayingFullscreen) video.webkitExitFullscreen(); } catch (e) { /* already closing */ }
    }
    try {
      if (document.fullscreenElement) Promise.resolve(document.exitFullscreen()).catch(() => {});
      else if (document.webkitFullscreenElement) document.webkitExitFullscreen();
    } catch (e) { /* already closing */ }
  }

  // MARK: Lists

  function videoIDs(root) {
    const ids = new Set(), links = Array.from(root.querySelectorAll(LINKS));
    if (root.matches('a')) links.push(root);
    let unknown = false;
    for (const link of links) {
      const url = linkURL(link.getAttribute('href'));
      if (!url) continue;        // another site's link
      const parts = url.pathname.split('/');
      const id = parts[1] === 'watch' ? url.searchParams.get('v') : ['shorts', 'live', 'embed'].includes(parts[1]) ? parts[2] : null;
      if (id && VIDEO_ID.test(id)) ids.add(id); else unknown = true;
    }
    return { ids: [...ids], unknown };
  }
  /** True only when every channel the card names, in its links or in YouTube's data for its video, is approved. */
  function cardApproved(card) {
    const linked = Array.from(card.querySelectorAll(CHANNEL_LINKS), (a) => channelFrom(a.getAttribute('href')));
    const channels = [];
    for (const id of videoIDs(card).ids) {
      if (owners.has(id)) channels.push(owners.get(id));
      else if (listed.has(id)) channels.push(...listed.get(id));
    }
    // A link QuietFeed can't read (null) hides the card unless YouTube's data named the channel.
    channels.push(...(channels.length ? linked.filter(Boolean) : linked));
    // A channel's own Videos, Shorts and Live tabs hold only its uploads, and their cards don't repeat its name.
    if (!channels.length && page.kind === 'channel' && page.uploads) channels.push(page.channel);
    return channels.length > 0 && channels.every((channel) => channel && isApproved(channel));
  }
  const mark = (el, name, on) => { if (el.hasAttribute(name) !== on) el.toggleAttribute(name, on); };
  function scan(verdict) {
    const cards = Array.from(document.querySelectorAll(CARDS));
    let visible = 0;
    // Innermost first, so a wrapper shows when something inside it may.
    for (const card of cards.reverse()) {
      const inner = card.querySelector(CARDS);
      const ok = inner ? !!card.querySelector(CARDS.split(',').map((tag) => tag + '[' + OK + ']').join(',')) : cardApproved(card);
      mark(card, OK, ok);
      if (ok) visible++;
    }
    for (const link of document.querySelectorAll(LINKS)) {
      const card = link.closest(CARDS);
      const { ids, unknown } = videoIDs(link);
      mark(link, OK, card ? card.hasAttribute(OK) : !unknown && ids.every((id) => {
        const owner = owners.get(id);
        return owner ? isApproved(owner) : listed.has(id) && listed.get(id).every(isApproved);
      }));
    }
    // Channels offered as search results. Menus, the top bar and account links are left alone.
    const results = location.pathname === '/results';
    for (const link of document.querySelectorAll(results ? CHANNEL_LINKS : '[' + HIDE + ']')) {
      const channel = channelFrom(link.getAttribute('href'));
      mark(link, HIDE, results && !!channel && !isApproved(channel) && !link.closest(CARDS + ',ytm-mobile-topbar-renderer,' +
        'ytm-menu-popup-renderer,ytm-bottom-sheet-renderer,header,nav,[role="dialog"],[role="menu"]'));
    }
    if (visible !== lastOK || cards.length < cardsAtLastOK) { lastOK = visible; cardsAtLastOK = cards.length; }
    // With everything hidden, YouTube's loader is always on screen and would fetch pages for ever.
    mark(document.documentElement, STOP, cards.length - cardsAtLastOK > MAX_HIDDEN_RUN);
    showNote(verdict === 'ok' && page.kind !== 'video' && cards.length > 0 && visible === 0);
  }

  // MARK: What the person sees

  const CSS = 'html[' + PAGE + '] :is(' + CARDS + '):not([' + OK + ']){display:none!important}' +
    'html[' + PAGE + '] :is(' + LINKS + '):not([' + OK + ']){display:none!important}' +
    'html[' + PAGE + '] [' + HIDE + ']{display:none!important}' +
    'html[' + STOP + '] ytm-continuation-item-renderer{display:none!important}' +
    // The top bar, its search box and menus stay usable; the video page under the card does not.
    'html[' + PAGE + '="blocked"] body{visibility:hidden!important}' +
    'html[' + PAGE + '="blocked"] :is(ytm-mobile-topbar-renderer,ytm-pivot-bar-renderer,ytm-menu-popup-renderer){visibility:visible!important}';
  const SHADOW_CSS = ':host{all:initial;color-scheme:light dark}' +
    '.cover{position:fixed;inset:0;z-index:2147483647;display:flex;align-items:center;justify-content:center;box-sizing:border-box;' +
    'padding:calc(24px + env(safe-area-inset-top)) 24px calc(24px + env(safe-area-inset-bottom));overflow:auto;background:#f4f6fa;color:#10151f;' +
    'font:400 17px/1.45 -apple-system,system-ui,sans-serif}' +
    '.card{max-width:380px;width:100%;text-align:center;margin:auto}' +
    'h1{font-size:22px;line-height:1.25;font-weight:650;margin:0 0 8px;outline:none}p{margin:0 0 20px;color:#4a5568;overflow-wrap:anywhere}' +
    'button{display:block;width:100%;min-height:48px;margin:0 0 10px;padding:10px 16px;border:1px solid #b9c3d3;border-radius:14px;' +
    'background:#fff;color:#10151f;font:600 17px/1.3 -apple-system,system-ui,sans-serif;cursor:pointer}' +
    'button.main{background:#1f5fbf;border-color:#1f5fbf;color:#fff}button:focus-visible{outline:3px solid #6aa5ff;outline-offset:2px}button:disabled{opacity:.55}' +
    '.checking{opacity:0;animation:appear .2s ease-out .6s forwards}@keyframes appear{to{opacity:1}}' +
    '.note{position:fixed;left:50%;top:45%;transform:translate(-50%,-50%);z-index:2147483000;pointer-events:none;box-sizing:border-box;' +
    'max-width:calc(100% - 48px);padding:12px 18px;border-radius:14px;background:#fff;color:#10151f;border:1px solid #d5dce8;text-align:center;' +
    'font:500 16px/1.4 -apple-system,system-ui,sans-serif}' +
    '@media(prefers-color-scheme:dark){.cover{background:#0c1017;color:#f1f4f9}p{color:#aab4c4}button{background:#1a212d;border-color:#3a4557;color:#f1f4f9}' +
    'button.main{background:#2f6fd0;border-color:#2f6fd0}.note{background:#1a212d;color:#f1f4f9;border-color:#3a4557}}' +
    '@media(prefers-reduced-motion:reduce){.checking{animation-duration:.01s}}';

  function make(tag, text, className) {
    const el = document.createElement(tag);
    if (text) el.textContent = text;
    if (className) el.className = className;
    return el;
  }
  function shadowHost(id, content) {
    const el = make('div');
    el.id = id;
    const root = el.attachShadow({ mode: 'open' });
    root.append(make('style', SHADOW_CSS), content);
    document.documentElement.append(el);
    return el;
  }
  function showNote(on) {
    if (!on) { if (note) note.remove(); note = null; return; }
    if (note && note.isConnected) return;
    const text = make('div', 'Nothing here from your channels', 'note');
    text.setAttribute('role', 'status');
    note = shadowHost('qf-approved-note', text);
  }
  function goBack() {
    const from = location.href;
    if (history.length > 1) history.back();
    // Nothing to go back to: leave for the (filtered) home page instead of a dead button.
    setTimeout(() => { if (enabled && location.href === from) location.assign('/'); }, history.length > 1 ? 800 : 0);
  }
  const bridge = () => {
    const handlers = window.webkit && window.webkit.messageHandlers;
    return handlers && handlers.stillfeed || null;
  };
  function showCover(verdict, channel) {
    const who = complete(channel);
    const key = verdict === 'ok' ? '' : verdict + '|' + href + '|' + (who ? who.id + '|' + who.handle : '');
    if (key === shown && (!key || host.isConnected)) return;
    shown = key;
    if (host) host.remove();
    host = null;
    if (!key) return;
    const cover = make('div', '', 'cover'), card = make('div', '', 'card');
    cover.append(card);
    if (verdict === 'pending') {
      const text = make('p', 'Checking this channel…', 'checking');
      text.setAttribute('role', 'status');
      card.append(text);
      host = shadowHost('qf-approved-cover', cover);
      return;
    }
    card.setAttribute('role', 'alertdialog');
    card.setAttribute('aria-labelledby', 'title');
    card.setAttribute('aria-describedby', 'detail');
    const title = make('h1', who ? 'This channel isn\'t on your list' : 'QuietFeed can\'t tell which channel this is');
    title.id = 'title';
    title.tabIndex = -1;
    const detail = make('p', who ? (who.handle ? '@' + who.handle : who.id) : 'Only channels on your list can open, so this stays closed.');
    detail.id = 'detail';
    const back = make('button', 'Go back', 'main');
    back.type = 'button';
    back.addEventListener('click', goBack);
    card.append(title, detail, back);
    // An extra sign-in tab has no bridge to the app, so it doesn't offer what it can't do.
    if (who && bridge()) {
      const ask = make('button', 'Ask a parent to add it');
      ask.type = 'button';
      ask.addEventListener('click', () => {
        ask.disabled = true;
        setTimeout(() => { ask.disabled = false; }, 1500);
        bridge().postMessage({ type: 'approvedChannelAsk', channelId: who.id || '', handle: who.handle || '' });
      });
      card.append(ask);
    }
    host = shadowHost('qf-approved-cover', cover);
    const active = document.activeElement;
    if (!active || !active.matches('input,textarea')) title.focus({ preventScroll: true });
  }

  // MARK: Keeping up with the page

  function refresh() {
    if (href === location.href) return;
    href = location.href;
    page = classify();
    navigatedAt = Date.now();
    seen = new Map();
    lastOK = cardsAtLastOK = 0;
    evaluate();
  }
  function evaluate() {
    if (!enabled || !document.documentElement) return;
    if (href !== location.href) { refresh(); return; }
    readPage();
    const { verdict, channel } = pageVerdict();
    if (document.documentElement.getAttribute(PAGE) !== verdict) document.documentElement.setAttribute(PAGE, verdict);
    if (!document.getElementById('qf-approved-style')) {
      const style = make('style', CSS);
      style.id = 'qf-approved-style';
      document.documentElement.append(style);
    }
    showCover(verdict, channel);
    enforce(verdict);
    scan(verdict);
    // Player state changes without touching the document, so an undecided or blocked page is looked at again.
    clearTimeout(tickTimer);
    tickTimer = verdict === 'ok' && !held.size ? null : setTimeout(evaluate, verdict === 'blocked' ? 1000 : 250);
  }
  function schedule() {
    if (enabled && scanTimer === null) scanTimer = setTimeout(() => { scanTimer = null; evaluate(); }, SCAN_DELAY);
  }
  for (const name of ['pushState', 'replaceState']) {
    const original = history[name];
    history[name] = function () {
      const result = original.apply(this, arguments);
      if (enabled) refresh();
      return result;
    };
  }
  for (const name of ['popstate', 'hashchange', 'pageshow', 'DOMContentLoaded', 'load']) {
    window.addEventListener(name, () => { if (enabled) evaluate(); });
  }
  // YouTube's answers to in-page navigation. They are read from a copy and never changed.
  const nativeFetch = window.fetch;
  if (typeof nativeFetch === 'function') {
    window.fetch = function (input) {
      const request = nativeFetch.apply(this, arguments);
      const url = typeof input === 'string' ? input : input && (input.url || input.href) || '';
      if (enabled && API.test(url)) {
        request.then((response) => response.clone().json()).then((data) => { learn(data); evaluate(); }).catch(() => {});
      }
      return request;
    };
  }
  const nativeOpen = window.XMLHttpRequest && XMLHttpRequest.prototype.open;
  if (nativeOpen) {
    XMLHttpRequest.prototype.open = function (method, url) {
      if (enabled && API.test(String(url))) {
        this.addEventListener('load', () => {
          try {
            const data = this.responseType === 'json' ? this.response : JSON.parse(this.responseText);
            learn(data);
            evaluate();
          } catch (e) { /* not readable: the page stays unidentified */ }
        }, { once: true });
      }
      return nativeOpen.apply(this, arguments);
    };
  }

  function configure(next) {
    approved = (next && Array.isArray(next.channels) ? next.channels : [])
      .map((c) => ({ id: cleanID(c && c.id), handle: cleanHandle(c && c.handle) }))
      .filter((c) => c.id || c.handle);
    if (next && next.enabled === false) { stop(); return; }
    enabled = true;
    if (!observer) {
      observer = new MutationObserver(schedule);
      observer.observe(document, { childList: true, subtree: true, attributes: true, attributeFilter: ['href'] });
    }
    seen = new Map();
    evaluate();
  }
  function stop() {
    enabled = false;
    if (observer) observer.disconnect();
    observer = null;
    clearTimeout(scanTimer);
    clearTimeout(tickTimer);
    scanTimer = tickTimer = null;
    if (host) host.remove();
    host = null;
    shown = href = '';
    showNote(false);
    const style = document.getElementById('qf-approved-style');
    if (style) style.remove();
    for (const name of [OK, HIDE, PAGE, STOP]) {
      for (const el of document.querySelectorAll('[' + name + ']')) el.removeAttribute(name);
    }
    for (const [media, waiting] of held) start(media, waiting);
    held.clear();
    loose.clear();
  }
  Object.defineProperty(window, '__quietfeedApprovedChannels', { value: Object.freeze({ configure }) });
  configure(options);
})
