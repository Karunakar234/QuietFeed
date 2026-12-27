// QuietFeed's menu over YouTube: channel up (on every Samsung remote) or green opens it. While it is open the remote belongs to it.
(function () {
  var OPEN = [427, 404], DOWN = 428, BACK = [10009, 27], OK = 13;
  var SLEEP = [0, 15, 30, 45, 60, 90];
  var store = window.__qfStore, host = null, rows = [], at = 0, sleepAt = 0, sleepTimer = null, changed = false, down = {};

  var CSS = ':host{all:initial}*{box-sizing:border-box;margin:0}' +
    '.scrim{position:fixed;top:0;left:0;right:0;bottom:0;background:rgba(23,20,76,.45);font-family:"SamsungOneUI",Roboto,sans-serif;color:#17144c}' +
    '.panel{position:absolute;top:0;left:0;bottom:0;width:46vw;max-width:900px;padding:5vh 2.700vw;overflow:hidden;background:linear-gradient(135deg,#f9faff,#eff3ff 55%,#ece6ff)}' +
    'h1{font-size:4.400vh;font-weight:900}h2{font-size:3vh;font-weight:700;margin:3.200vh 0 1vh}p{font-size:2.400vh;color:#414574;margin:.4vh 0 2vh}' +
    '.row{display:flex;align-items:center;min-height:9vh;padding:1.300vh 1.600vw;margin-top:1.200vh;border-radius:2.600vh;background:rgba(255,255,255,.5)}' +
    '.row div{flex:1;min-width:0}.row b,.row small{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.row b{font-size:3vh}.row small{font-size:2.300vh;color:#414574;margin-top:.3vh}' +
    '.row em{font-style:normal;font-weight:700;font-size:2.700vh;color:#1845d9;margin-left:1.500vw}' +
    '.on{background:#fff;box-shadow:0 0 0 .55vh #1845d9,0 1.400vh 3vh rgba(0,92,226,.25)}' +
    'i{position:relative;width:9.200vh;height:5.400vh;border-radius:2.700vh;margin-left:1.500vw;background:rgba(23,20,76,.24)}i:after{content:"";position:absolute;top:.6vh;left:.6vh;width:4.200vh;height:4.200vh;border-radius:50%;background:#fff}i.yes{background:#1845d9}i.yes:after{left:4.400vh}' +
    '.bar{height:.6vh;border-radius:.3vh;background:rgba(23,20,76,.16);margin-top:.9vh}.bar span{display:block;height:100%;border-radius:.3vh;background:#1845d9}';

  // Built with createElement and textContent: YouTube's page refuses HTML strings, and titles are not ours.
  function el(tag, cls, text) { var n = document.createElement(tag); if (cls) n.className = cls; if (text) n.textContent = text; return n; }
  function clock(s) { var h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = ('0' + Math.floor(s % 60)).slice(-2); return h ? h + ':' + ('0' + m).slice(-2) + ':' + x : m + ':' + x; }

  function go(v, from) {
    close(true);
    // A fresh load, so the place is set on this video and never on the one still playing.
    try { sessionStorage.setItem('__qfPending', JSON.stringify({ v: v.id, t: from, token: String(Date.now()) })); } catch (e) {}
    location.hash = '#/watch?v=' + v.id;
    location.reload();
  }

  function build() {
    var panel = el('div', 'panel');
    rows = [];
    function row(title, detail, end, pick) {
      var r = el('div', 'row'), words = el('div');
      words.appendChild(el('b', '', title));
      if (detail) words.appendChild(el('small', '', detail));
      r.appendChild(words);
      if (typeof end === 'boolean') r.appendChild(el('i', end ? 'yes' : ''));
      else if (end) r.appendChild(el('em', '', end));
      r.pick = pick;
      rows.push(r);
      panel.appendChild(r);
      return words;
    }
    panel.appendChild(el('h1', '', 'QuietFeed'));
    panel.appendChild(el('p', '', 'YouTube, without the pull.'));
    var now = store.current;
    if (now) row(store.isSaved(now.id) ? 'Saved to Watch Later' : 'Save to Watch Later', now.title, '', function () { store.toggleSaved(now); draw(); });
    row('Sleep timer', 'Pauses the video when the time runs out.', sleepAt ? SLEEP[sleepAt] + ' min' : 'Off', function () {
      sleepAt = (sleepAt + 1) % SLEEP.length;
      clearTimeout(sleepTimer);
      if (sleepAt) sleepTimer = setTimeout(function () { sleepAt = 0; var v = document.querySelector('video'); if (v) v.pause(); }, SLEEP[sleepAt] * 60000);
      draw();
    });
    panel.appendChild(el('h2', '', 'Filters'));
    [['hideShorts', 'Hide Shorts', 'Removes Shorts before YouTube draws them.'], ['skipAds', 'Skip ads', 'Uses the same filter as QuietFeed on Fire TV.']].forEach(function (f) {
      row(f[1], f[2], store.get(f[0]), function () { store.set(f[0], !store.get(f[0])); changed = true; draw(); });
    });
    var resume = store.resumable().filter(function (v) { return !now || v.id !== now.id; }).slice(0, 6);
    if (resume.length) panel.appendChild(el('h2', '', 'Continue'));
    resume.forEach(function (v) {
      var words = row(v.title || 'YouTube video', v.by, clock(v.d - v.t) + ' left', function () { go(v, v.t); });
      var bar = el('div', 'bar'), fill = el('span');
      fill.style.width = Math.round(v.t / v.d * 100) + '%';
      bar.appendChild(fill); words.appendChild(bar);
    });
    var saved = store.get('saved').slice(0, 20);
    if (saved.length) panel.appendChild(el('h2', '', 'Watch Later'));
    saved.forEach(function (v) { row(v.title || 'YouTube video', v.by, v.d ? clock(v.d) : '', function () { go(v, 0); }); });
    if (store.get('history').length) row('Clear watch history', 'Empties Continue. Watch Later is kept.', '', function () { store.clearHistory(); draw(); });
    row('Close menu', changed ? 'YouTube reloads to apply your filters.' : '', '', function () { close(); });
    return panel;
  }

  function draw() {
    var scrim = host.shadowRoot.querySelector('.scrim'), old = scrim.firstChild, scroll = old ? old.scrollTop : 0;
    var panel = build();
    if (old) scrim.replaceChild(panel, old); else scrim.appendChild(panel);
    panel.scrollTop = scroll;
    select(Math.min(at, rows.length - 1));
  }

  function select(i) {
    if (rows[at]) rows[at].classList.remove('on');
    at = Math.max(0, Math.min(rows.length - 1, i));
    var r = rows[at], panel = r.parentNode;
    r.classList.add('on');
    var margin = panel.clientHeight * 0.14;
    if (at === 0) panel.scrollTop = 0;
    else if (r.offsetTop - margin < panel.scrollTop) panel.scrollTop = r.offsetTop - margin;
    else if (r.offsetTop + r.offsetHeight + margin > panel.scrollTop + panel.clientHeight) panel.scrollTop = r.offsetTop + r.offsetHeight + margin - panel.clientHeight;
  }

  function open() {
    if (host || !document.body) return;
    host = document.createElement('div');
    host.style.cssText = 'position:fixed;top:0;left:0;z-index:2147483647';
    var shadow = host.attachShadow({ mode: 'open' }), style = document.createElement('style');
    style.textContent = CSS;
    shadow.appendChild(style);
    shadow.appendChild(el('div', 'scrim'));
    document.body.appendChild(host);
    at = 0;
    draw();
  }

  function close(quiet) {
    if (host) host.remove();
    host = null;
    if (changed && !quiet) location.reload();
  }

  function stop(e) { e.preventDefault(); e.stopImmediatePropagation(); }
  window.addEventListener('keydown', function (e) {
    var key = e.keyCode;
    if (OPEN.indexOf(key) >= 0) { stop(e); down[key] = true; if (!e.repeat) { if (host) close(); else open(); } return; }
    if (!host) return;
    stop(e);
    down[key] = true;
    if (key === 38) select(at - 1);
    else if (key === 40) select(at + 1);
    else if (key === DOWN) select(at + 5);
    else if (key === OK && !e.repeat) rows[at].pick();
    else if (BACK.indexOf(key) >= 0) close();
  }, true);
  // A key pressed in the menu must not finish in YouTube, even when the press closed the menu.
  ['keyup', 'keypress'].forEach(function (type) {
    window.addEventListener(type, function (e) {
      var ours = down[e.keyCode];
      if (type === 'keyup') delete down[e.keyCode];
      if (host || ours) stop(e);
    }, true);
  });
})();
