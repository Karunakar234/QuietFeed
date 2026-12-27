// Navigation, focus after a rebuild, dialogs, and what each control does.
(function () {
  var store = QF.store, app = document.getElementById('app'), overlay = document.getElementById('overlay'), toastEl = document.getElementById('toast');
  var state = { screen: 'home', channel: 'all', range: 'week', picked: {} };
  var opening = false, toastTimer = null;

  function byKey(key, scope) { return QF.items(scope).filter(function (el) { return el.getAttribute('data-key') === key; })[0]; }

  function wire(scope) {
    QF.items(scope).forEach(function (el) {
      var name = el.getAttribute('data-act'), arg = el.getAttribute('data-arg');
      el.onpick = function () { actions[name](arg, el); };
      if (/^open/.test(name) && name !== 'open-hero') el.onhold = function () { options(arg); };
    });
  }

  function show(screen, key, scroll) {
    state.screen = screen;
    document.body.className = (store.get('reduced') ? 'reduced ' : '') + 'glass' + store.get('glass');
    var html = QF.pages[screen](state);
    var bare = screen === 'welcome' || screen === 'pick';
    app.innerHTML = bare ? html : QF.shell(screen === 'apps' ? 'home' : screen, html);
    wire(app);
    var page = app.querySelector('.page');
    // Home starts straight on the first app, or on the big button once there is something to go back to.
    if (!key && screen === 'home' && !store.recent().length) key = 'open.' + (app.querySelector('[data-act="open"]') || document.body).getAttribute('data-arg');
    var target = (key && byKey(key, app)) || QF.items(page || app)[0] || QF.items(app)[0];
    if (page && scroll) page.scrollTop = scroll;
    QF.focus(target);
  }

  /** Rebuilds the screen after a change and puts focus and scroll back where they were. */
  function refresh(key) {
    var page = app.querySelector('.page'), now = QF.focused(), rows = Array.prototype.map.call(app.querySelectorAll('.row-scroll'), function (r) { return r.scrollLeft; });
    show(state.screen, key || (now && now.getAttribute('data-key')), page ? page.scrollTop : 0);
    Array.prototype.forEach.call(app.querySelectorAll('.row-scroll'), function (r, i) { if (rows[i] !== undefined) r.scrollLeft = rows[i]; });
    if (QF.focused()) QF.focus(QF.focused());
  }

  function toast(message) {
    toastEl.textContent = message;
    toastEl.className = 'show';
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { toastEl.className = ''; }, 4000);
  }

  /** Cancel has focus first, so a stray OK never deletes anything. */
  function ask(title, message, action, danger, yes) {
    var back = QF.focused();
    overlay.innerHTML = '<div class="dialog" role="dialog"><h2>' + title + '</h2><p>' + message + '</p><div class="btns end"><div class="btn" data-f tabindex="-1" role="button">Cancel</div><div class="btn ' + (danger ? 'danger' : 'primary') + '" data-f tabindex="-1" role="button">' + action + '</div></div></div>';
    var b = overlay.querySelectorAll('.btn');
    var close = overlay.close = function () { overlay.innerHTML = ''; QF.focus(back); };
    b[0].onpick = close;
    b[1].onpick = function () { close(); yes(); };
    QF.focus(b[0]);
  }

  /** What can be done with one app, the likeliest first and already focused. */
  function options(id) {
    var back = QF.focused(), p = QF.platform(id), starred = store.flag('favorites', id);
    var rows = [['play', 'Open', function () { open(id); }], ['star', starred ? 'Remove star' : 'Star and move to the front', function () { star(id); }],
      ['minus', 'Remove from My apps', function () { store.setFlag('enabled', id, false); toast(p.name + ' removed. Turn it back on in Settings.'); refresh(); }]];
    overlay.innerHTML = '<div class="dialog menu" role="dialog"><div class="menuhead">' + QF.brand(id, 88) + '<h2>' + p.name + '</h2></div>' + rows.map(function (r, i) {
      return '<div class="row" data-f tabindex="-1" role="button">' + QF.icon(r[0], 44, i === 2 ? '#b31b39' : '#1845d9') + '<div class="grow"><b>' + r[1] + '</b></div></div>';
    }).join('') + '</div>';
    var close = overlay.close = function () { overlay.innerHTML = ''; QF.focus(back); };
    var els = overlay.querySelectorAll('.row');
    rows.forEach(function (r, i) { els[i].onpick = function () { close(); r[2](); }; });
    QF.focus(els[0]);
  }

  /** Play from anywhere on Home does what the big button does. */
  QF.play = function () {
    var hero = !overlay.firstChild && state.screen === 'home' && app.querySelector('[data-act="open-hero"]');
    if (hero) hero.onpick();
  };

  function open(id) {
    if (opening) return;
    if (store.focus.blocking()) return ask('Focus is on', 'Platform opening is blocked inside QuietFeed until the focus session ends.', 'View session', false, function () { show('blocking'); });
    var p = QF.platform(id);
    opening = true;
    toast('Opening ' + p.name + '…');
    QF.launch(p, function (problem) {
      opening = false;
      if (problem) toast(problem); else store.recordOpen(id);
    });
  }

  function star(id) {
    var on = !store.flag('favorites', id), name = QF.platform(id).name;
    store.setFlag('favorites', id, on);
    toast(on ? name + ' moved to the front of My apps' : name + ' is no longer a favorite');
    refresh();
  }

  function flip(key) { store.set(key, !store.get(key)); refresh(); }
  function finishPick() {
    QF.platforms.forEach(function (p) { store.setFlag('enabled', p.id, !!state.picked[p.id]); });
    store.set('onboarded', true);
    show('home');
  }

  var actions = {
    tab: function (id) { if (state.screen === id) QF.focus(QF.items(app.querySelector('.page'))[0]); else show(id); },
    status: function (id) { show(id); },
    apps: function () { show('apps'); },
    channel: function (id) { state.channel = id; refresh(); },
    range: function (id) { state.range = id; refresh(); },
    pick: function () { show('pick'); },
    'toggle-pick': function (id) { if (state.picked[id]) delete state.picked[id]; else state.picked[id] = true; refresh(); },
    'finish-pick': function () { if (Object.keys(state.picked).length) finishPick(); else toast('Choose at least one platform, or Not now.'); },
    'skip-pick': function () { state.picked = {}; finishPick(); },
    'focus-main': function (what) { var f = store.focus; if (what === 'pause') f.pause(); else if (what === 'resume') f.resume(); else f.start(Number(what)); show('blocking'); firstBlocking(); },
    'focus-start': function (minutes) { store.focus.start(Number(minutes)); show('blocking'); firstBlocking(); },
    'focus-stop': function () { store.focus.stop(); show('blocking'); },
    blocks: function () { flip('blocks'); },
    glass: function () { store.set('glass', (store.get('glass') + 1) % 3); refresh(); },
    reduced: function () { flip('reduced'); },
    enable: function (id) { store.setFlag('enabled', id, !store.flag('enabled', id)); refresh(); },
    'home-section': function (id) { store.setFlag('hidden', id, !store.flag('hidden', id)); refresh(); },
    'clear-opens': function () { ask('Clear activity?', 'Stats and Recently used start again from empty. Favorites are kept.', 'Clear', true, function () { store.clearOpens(); refresh(); }); },
    reset: function () { ask('Delete everything QuietFeed has stored on this TV?', 'Your platforms, favorites, activity and settings are erased.', 'Delete my data', true, function () { store.reset(); state.picked = {}; state.channel = 'all'; show('welcome'); }); },
    about: function () {}
  };
  ['open', 'open-hero', 'open-recent', 'open-explore', 'open-all', 'open-library', 'open-star'].forEach(function (n) { actions[n] = open; });
  function firstBlocking() { QF.focus(QF.items(app.querySelector('.page'))[0]); }

  QF.back = function () {
    if (overlay.firstChild) return overlay.close();
    if (state.screen === 'pick') return show('welcome');
    // From the page, Back goes up to the tabs; from the tabs, Home; from Home's tab, out.
    var page = app.querySelector('.page'), tab = app.querySelector('.dock .current');
    if (state.screen !== 'apps' && page && tab && page.contains(QF.focused())) { page.scrollTop = 0; return QF.focus(tab); }
    if (state.screen !== 'home' && state.screen !== 'welcome') return show('home');
    ask('Exit QuietFeed?', 'You can open it again from the TV’s home screen.', 'Exit', false, function () {
      try { tizen.application.getCurrentApplication().exit(); } catch (e) {}
    });
  };

  // The Focus countdown, and the change when it runs out.
  var wasActive = store.focus.active();
  setInterval(function () {
    var active = store.focus.active();
    if (wasActive && !active && store.get('focus') && !store.focus.paused()) { // ran out, not ended by hand
      store.focus.stop();
      toast('Focus session complete');
      if (!overlay.firstChild && state.screen !== 'pick') refresh();
    }
    wasActive = active;
    var clock = document.getElementById('clock'), arc = document.getElementById('arc');
    if (clock && active) {
      clock.textContent = QF.clock(store.focus.left());
      arc.setAttribute('stroke-dasharray', arc.getAttribute('data-c') * store.focus.part() + ' ' + arc.getAttribute('data-c'));
    }
  }, 1000);

  // Back from another app: what was just opened moves to the front.
  document.addEventListener('visibilitychange', function () {
    if (!document.hidden && !overlay.firstChild && ['home', 'library', 'stats'].indexOf(state.screen) >= 0) refresh();
  });

  show(store.get('onboarded') ? 'home' : 'welcome');
})();
