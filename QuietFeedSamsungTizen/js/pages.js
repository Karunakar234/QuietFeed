// The screens. Each returns HTML; actions are attached by name after it is on screen (see main.js).
(function () {
  var store = QF.store, icon = QF.icon, brand = QF.brand;
  var CYAN = '#1845d9';
  var esc = function (t) { return String(t).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); };
  QF.esc = esc;

  // MARK: Pieces

  var act = function (name, arg) { return ' data-f tabindex="-1" role="button" data-act="' + name + '"' + (arg === undefined ? '' : ' data-arg="' + arg + '"') + ' data-key="' + name + (arg === undefined ? '' : '.' + arg) + '"'; };
  var button = function (label, sym, name, arg, kind) { return '<div class="btn ' + (kind || '') + '"' + act(name, arg) + '>' + (sym ? icon(sym, 34) : '') + '<span>' + esc(label) + '</span></div>'; };
  var title = function (t, sub) { return '<h1>' + t + '</h1><p class="sub">' + sub + '</p>'; };
  var section = function (t, sym) { return '<h2>' + (sym ? icon(sym, 40, CYAN) : '') + '<span>' + t + '</span></h2>'; };
  var card = function (t, sym, body) { return '<div class="glass card">' + (t ? '<h3>' + icon(sym, 38, CYAN) + '<span>' + t + '</span></h3>' : '') + body + '</div>'; };
  var row = function (o) {
    return '<div class="row"' + act(o.act, o.arg) + (o.on === undefined ? '' : ' aria-pressed="' + o.on + '"') + '>' + (o.icon || '') + '<div class="grow"><b>' + o.title + '</b>' + (o.detail ? '<small>' + o.detail + '</small>' : '') + '</div>' +
      (o.on !== undefined ? '<i class="switch' + (o.on ? ' yes' : '') + '"></i>' : '') + (o.value ? '<em>' + o.value + '</em>' : '') + '</div>';
  };
  var empty = function (sym, t, m) { return '<div class="glass empty"><div class="crystal mark">' + icon(sym, 52, CYAN) + '</div><b>' + t + '</b><p>' + m + '</p></div>'; };
  var tile = function (p, from) {
    return '<div class="tile"><div class="crystal" style="--tint:' + p.accent + '"' + act(from, p.id) + ' aria-label="' + p.name + '">' + brand(p.id, 92) +
      (store.flag('favorites', p.id) ? '<span class="starred">' + icon('star', 32, '#ffb000') + '</span>' : '') + '</div><span>' + p.name + '</span></div>';
  };
  // A platform with a tick when it is on. Three to a row, so 28 of them are a short trip.
  var pick = function (p, on, name) {
    return '<div class="glass pick' + (on ? ' sel' : '') + '" style="--tint:' + p.accent + '"' + act(name, p.id) + ' aria-pressed="' + on + '">' + brand(p.id, 80) + '<div class="grow"><b>' + p.name + '</b><small>' + p.about + '</small></div>' + (on ? icon('check', 40, CYAN) : '') + '</div>';
  };
  var chips = function (list, now, name) {
    return '<div class="glass dockish chips">' + list.map(function (c) {
      return '<div class="chip' + (c[0] === now ? ' sel' : '') + '"' + act(name, c[0]) + '>' + (c[2] ? icon(c[2], 36) : '') + '<span>' + c[1] + '</span></div>';
    }).join('') + '</div>';
  };
  var ART = ['images/rail.jpg', 'images/orbit.jpg', 'images/hero.jpg'];
  var artCard = function (p, i, line, from) {
    return '<div class="art lean' + i % 2 + '"' + act(from, p.id) + ' aria-label="Open ' + p.name + '"><img src="' + ART[i % 3] + '" alt=""><div class="shade"></div>' + brand(p.id, 60) + '<div class="cap"><b>' + p.name + '</b><small>' + line + '</small></div></div>';
  };

  function ago(time) {
    var m = Math.round((Date.now() - time) / 60000);
    if (m < 1) return 'Opened just now';
    if (m < 60) return 'Opened ' + m + ' min ago';
    if (m < 1440) { var h = Math.round(m / 60); return 'Opened ' + h + (h === 1 ? ' hour ago' : ' hours ago'); }
    var d = Math.round(m / 1440);
    return 'Opened ' + d + (d === 1 ? ' day ago' : ' days ago');
  }
  function clock(ms) {
    var s = Math.ceil(ms / 1000), m = Math.floor(s / 60);
    return m + ':' + ('0' + s % 60).slice(-2);
  }
  QF.clock = clock;

  // MARK: Shell

  QF.tabs = [['home', 'Home', 'home'], ['blocking', 'Blocking', 'shield'], ['stats', 'Stats', 'chart'], ['library', 'Library', 'library'], ['settings', 'Settings', 'gear']];
  QF.shell = function (tab, body) {
    return '<header><img src="images/brand.png" alt=""><span class="name">QuietFeed</span><nav class="glass dockish dock">' + QF.tabs.map(function (t) {
      return '<div class="tab' + (t[0] === tab ? ' current' : '') + '"' + act('tab', t[0]) + '>' + icon(t[2], 40) + '<span>' + t[1] + '</span></div>';
    }).join('') + '</nav></header><main class="page"><div class="body">' + body + '</div></main>' + hints(tab);
  };

  // What the remote's keys do here, always in the same place.
  function hints(tab) {
    var h = function (k, t) { return '<span><kbd>' + k + '</kbd>' + t + '</span>'; }, apps = tab === 'home' || tab === 'library';
    return '<footer class="hints">' + h('OK', apps ? 'Open' : 'Select') + (apps ? h('Hold OK', 'Options') : '') + h('CH ∧ ∨', 'Page up / down') + h('Back', 'Tabs') + '</footer>';
  }

  // MARK: Pages

  var P = QF.pages = {};

  P.welcome = function () {
    return '<div class="welcome"><img class="full" src="images/hero.jpg" alt=""><div class="veil"></div><div class="glass hello"><img src="images/brand.png" alt=""><h1>Keep your people. Skip the pull.</h1>' +
      '<p>Your entertainment in one calm place, with Focus sessions when you want a break from it.</p>' + button('Continue', null, 'pick', undefined, 'primary') + '</div></div>';
  };

  P.pick = function (state) {
    return '<div class="pickhead"><div class="crystal mark">' + icon('grid', 52, CYAN) + '</div><div><h1>Choose your platforms</h1><p class="sub">You can change this any time.</p></div></div><main class="page"><div class="body picks">' +
      QF.platforms.map(function (p) { return pick(p, !!state.picked[p.id], 'toggle-pick'); }).join('') + '</div></main><div class="pickfoot">' + button('Continue', null, 'finish-pick', undefined, 'primary' + (Object.keys(state.picked).length ? '' : ' dim')) + button('Not now', null, 'skip-pick') + '</div>';
  };

  P.home = function (state) {
    var apps = store.enabled().filter(function (p) { return QF.inChannel(state.channel, p); });
    var recent = store.recent().filter(function (r) { return QF.inChannel(state.channel, r[0]); });
    var shows = function (id) { return !store.flag('hidden', id); };
    var lead = recent[0] ? recent[0][0] : apps[0], out = '';
    if (shows('highlights')) {
      out += '<div class="hero"><img src="images/hero-fade.webp" alt=""><div class="say"><div class="big' + (recent[0] && lead.name.length > 10 ? ' long' : '') + '">' + (recent[0] ? lead.name : 'Sapphire') + '</div><p class="sub">' +
        (recent[0] ? ago(recent[0][1]) + '&ensp;•&ensp;' + lead.about : lead ? lead.name + '&ensp;•&ensp;' + lead.about : 'Choose the platforms you want here.') + '</p>' +
        (lead ? button('Open ' + lead.name, 'play', 'open-hero', lead.id, 'primary') : button('Manage platforms', 'grid', 'tab', 'settings', 'primary')) + '</div></div>';
    }
    out += chips(QF.channels, state.channel, 'channel');
    out += section('My apps') + (apps.length ? '' : '<p class="sub">No platforms here yet. Turn some on in Settings.</p>') +
      '<div class="row-scroll">' + apps.map(function (p) { return tile(p, 'open'); }).join('') +
      '<div class="tile"><div class="crystal"' + act('apps') + ' aria-label="All apps">' + icon('grid', 84, CYAN) + '</div><span class="link">All apps</span></div></div>';
    if (recent.length > 1 && shows('recent')) {
      out += section('Recently used', 'play') + '<div class="row-scroll arts">' + recent.slice(0, 8).map(function (r, i) { return artCard(r[0], i, ago(r[1]), 'open-recent'); }).join('') + '</div>';
    } else if (apps.length) {
      out += section('Explore') + '<div class="arts three">' + apps.slice(0, 3).map(function (p, i) { return artCard(p, i, p.about, 'open-explore'); }).join('') + '</div>';
    }
    if (shows('status')) {
      var n = store.opensIn('week').length, f = store.focus;
      out += '<div class="glass dockish chips status"><div class="chip"' + act('status', 'blocking') + '>' + icon('moon', 40, '#7140ce') + '<span>' + (f.active() ? 'Focus on' : f.paused() ? 'Focus paused' : 'Focus') + '</span></div>' +
        '<div class="chip"' + act('status', 'stats') + '>' + icon('chart', 40, CYAN) + '<span>' + n + (n === 1 ? ' app' : ' apps') + ' opened this week</span></div></div>';
    }
    return out;
  };

  P.apps = function () {
    var on = store.enabled();
    return title('All apps', 'Hold OK on an app to star or remove it.') +
      (on.length ? '' : empty('grid', 'Nothing here yet', 'Turn platforms on in Settings to see them here.')) +
      QF.categories.map(function (c) {
        var list = on.filter(function (p) { return p.category === c[0]; });
        return list.length ? card(c[1], c[2], '<div class="tiles">' + list.map(function (p) { return tile(p, 'open-all'); }).join('') + '</div>') : '';
      }).join('') + button('Manage platforms', 'gear', 'tab', 'settings');
  };

  P.blocking = function () {
    var f = store.focus, on = f.active(), paused = f.paused(), state = on ? 'Active' : paused ? 'Paused' : 'Ready';
    return title('Blocking', 'Local Focus controls for platforms opened from QuietFeed.') +
      card(null, null, '<div class="shieldrow">' + QF.shield(on || paused ? f.part() : 0.35, on) + '<div class="grow"><div class="state">Protection ' + state + '</div><p class="sub">' +
        (on ? 'Platform opening is paused for this Focus session.' : 'Ready to pause platform opening during a timed Focus session.') + '</p><em>Inside QuietFeed only</em></div>' + (on || paused ? '<div class="time" id="clock">' + clock(f.left()) + '</div>' : '') + '</div>') +
      card('Session controls', 'timer', '<div class="btns">' + (on || paused
        ? (on ? button('Pause session', 'pause', 'focus-main', 'pause') : button('Resume session', 'play', 'focus-main', 'resume', 'primary')) + button('End focus session', null, 'focus-stop', undefined, 'danger')
        : button('15 min', 'timer', 'focus-main', 15) + button('25 min', 'timer', 'focus-start', 25) + button('50 min', 'timer', 'focus-start', 50)) + '</div>' +
        row({ act: 'blocks', title: 'Block QuietFeed platforms', detail: 'Stops platform launchers while a Focus session is active.', on: store.get('blocks') })) +
      card('Protection scope', 'info', '<p class="line">' + icon('check', 38, CYAN) + 'Timed platform blocking</p><p class="line soft">' + icon('minus', 38) + 'Apps opened from the TV’s own home screen are not blocked</p>');
  };

  QF.shield = function (part, active) {
    var c = 2 * Math.PI * 38;
    return '<svg class="shield" width="248" height="248" viewBox="0 0 100 100" aria-hidden="true"><defs><linearGradient id="sg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#8cb3ff"/><stop offset=".5" stop-color="#1845d9"/><stop offset="1" stop-color="#7140ce"/></linearGradient></defs>' +
      '<g fill="none" stroke-width="1.400"><ellipse cx="50" cy="50" rx="48" ry="16" transform="rotate(-18 50 50)" stroke="rgba(0,92,226,.38)"/><ellipse cx="50" cy="50" rx="44" ry="14" transform="rotate(24 50 50)" stroke="rgba(113,64,206,.38)"/></g>' +
      '<circle cx="50" cy="50" r="38" fill="none" stroke="rgba(23,20,76,.16)" stroke-width="4.200"/><circle id="arc" data-c="' + c + '" cx="50" cy="50" r="38" fill="none" stroke="url(#sg)" stroke-width="4.200" stroke-linecap="round" transform="rotate(-90 50 50)" stroke-dasharray="' + c * part + ' ' + c + '"/>' +
      '<g transform="translate(29 29) scale(1.750)"><path fill="url(#sg)" d="M12 1l9 3.400V11c0 6.400-4 10.200-9 12-5-1.800-9-5.600-9-12V4.400z"/>' + (active ? '<path d="M8 12l3 3 5.400-6" fill="none" stroke="#fff" stroke-width="2.600" stroke-linecap="round" stroke-linejoin="round"/>' : '<path d="M8.600 8.400h2.300v7.200H8.600zM13.100 8.400h2.300v7.200h-2.300z" fill="#fff"/>') + '</g></svg>';
  };

  P.stats = function (state) {
    var opens = store.opensIn(state.range), by = {}, days = store.daily(state.range);
    opens.forEach(function (o) { by[o[0]] = (by[o[0]] || 0) + 1; });
    var rows = Object.keys(by).filter(QF.platform).map(function (id) { return [QF.platform(id), by[id]]; }).sort(function (a, b) { return b[1] - a[1]; });
    var busy = days.filter(function (d) { return d[1] > 0; }).length;
    var metric = function (sym, name, v) { return '<div class="glass metric"><small>' + icon(sym, 34, CYAN) + name + '</small><b>' + v + '</b></div>'; };
    return title('Stats', 'What you opened from QuietFeed. Samsung doesn’t share how long another app was used, so nothing here is a guess.') +
      chips([['today', 'Today'], ['week', 'Week'], ['month', 'Month'], ['all', 'All Time']], state.range, 'range') +
      '<div class="metrics">' + metric('stack', 'Opens', opens.length) + metric('grid', 'Platforms used', rows.length) + metric('chart', 'Active days', busy) + metric('star', 'Favorites', Object.keys(store.get('favorites')).length) + '</div>' +
      card('Daily opens', 'chart', opens.length ? bars(days) : '<p class="sub">Nothing opened in this range.</p>') +
      card('Platform breakdown', 'grid', rows.length ? rows.map(function (r) {
        var share = Math.round(r[1] / opens.length * 100);
        return '<div class="use">' + brand(r[0].id, 68) + '<div class="grow"><div class="usehead"><b>' + r[0].name + '</b><small>' + r[1] + (r[1] === 1 ? ' open' : ' opens') + ' · ' + share + '%</small></div><div class="track"><i style="width:' + share + '%;background:rgb(' + r[0].accent + ')"></i></div></div></div>';
      }).join('') : '<p class="sub">Open a platform to begin.</p>') +
      (rows[0] ? card('Local insight', 'sparkle', '<p class="insight">' + rows[0][0].name + ' is your most-opened platform for this range.</p>') : '') + button('Clear activity', 'trash', 'clear-opens');
  };

  function bars(days) {
    var max = Math.max.apply(null, days.map(function (d) { return d[1]; })), step = Math.max(1, Math.ceil(max / 3)), top = step * 3, W = 1640, H = 340, L = 60, B = 296;
    var every = Math.ceil(days.length / 8), slot = (W - L) / days.length, w = Math.min(slot * 0.62, 108), out = '';
    for (var i = 0; i <= 3; i++) { var y = B - (B - 12) * i / 3; out += '<path d="M' + L + ' ' + y + 'H' + W + '" stroke="rgba(23,20,76,.16)" stroke-width="2"/><text x="' + (L - 18) + '" y="' + (y + 8) + '" text-anchor="end">' + step * i + '</text>'; }
    days.forEach(function (d, i) {
      var x = L + slot * (i + 0.5), h = (B - 12) * d[1] / top, r = Math.min(10, w / 2), day = new Date(d[0]);
      if (h) out += '<path fill="url(#bar)" d="M' + (x - w / 2) + ' ' + B + 'v' + -(h - r) + 'q0 ' + -r + ' ' + r + ' ' + -r + 'h' + (w - 2 * r) + 'q' + r + ' 0 ' + r + ' ' + r + 'V' + B + 'z"/>';
      if ((days.length - 1 - i) % every === 0) out += '<text x="' + x + '" y="' + (H - 6) + '" text-anchor="middle">' + (days.length <= 7 ? ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][day.getDay()] : ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][day.getMonth()] + ' ' + day.getDate()) + '</text>';
    });
    return '<svg class="bars" width="' + W + '" height="' + H + '" viewBox="0 0 ' + W + ' ' + H + '" role="img" aria-label="Opens per day"><defs><linearGradient id="bar" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="' + B + '"><stop offset="0" stop-color="#7140ce"/><stop offset="1" stop-color="#1845d9"/></linearGradient></defs>' + out + '</svg>';
  }

  P.library = function () {
    var recent = store.recent(), stars = store.enabled().filter(function (p) { return store.flag('favorites', p.id); });
    var rows = '';
    for (var i = 0; i < recent.length; i += 3) rows += '<div class="arts three">' + recent.slice(i, i + 3).map(function (r, k) { return artCard(r[0], i + k, ago(r[1]), 'open-library'); }).join('') + '</div>';
    return title('Library', 'Your favorites and what you used last, stored only on this TV.') +
      section('Favorites', 'star') + (stars.length ? card(null, null, '<div class="tiles">' + stars.map(function (p) { return tile(p, 'open-star'); }).join('') + '</div>') : empty('star', 'No favorites yet', 'Hold OK on an app to star it. It also moves to the front of My apps.')) +
      section('Recently used', 'play') + (rows || empty('playRect', 'Nothing opened yet', 'Apps you open from QuietFeed appear here.')) +
      button('All apps', 'grid', 'apps', undefined, 'primary');
  };

  QF.glassNames = ['Subtle', 'Moderate', 'Strong'];
  P.settings = function () {
    return title('Settings', 'Appearance, platforms, Home and your data.') +
      card('Appearance', 'drop', row({ act: 'glass', title: 'Glass', detail: 'How solid cards look over the pearl background.', value: QF.glassNames[store.get('glass')] }) +
        row({ act: 'reduced', title: 'Reduce Visual Effects', detail: 'Solid surfaces without glows, tilt or animation. Try this on an older TV.', on: store.get('reduced') })) +
      QF.categories.map(function (c) {
        return card(c[1] + ' platforms', c[2], '<div class="picks">' + QF.platforms.filter(function (p) { return p.category === c[0]; }).map(function (p) { return pick(p, store.flag('enabled', p.id), 'enable'); }).join('') + '</div>');
      }).join('') +
      card('Home Screen', 'home', [['highlights', 'Highlights', 'The Sapphire artwork and what to open next.'], ['recent', 'Recently used', 'When off, Home shows Explore.'], ['status', 'Status', 'Focus and this week’s activity.']].map(function (h) {
        return row({ act: 'home-section', arg: h[0], title: h[1], detail: h[2], on: !store.flag('hidden', h[0]) });
      }).join('')) +
      card('Your data', 'trash', row({ act: 'clear-opens', title: 'Clear activity', detail: 'Empties Stats and Recently used. Favorites are kept.' }) + row({ act: 'reset', title: 'Delete my data', detail: 'Resets QuietFeed, as on first launch. Sign-ins in other apps aren’t touched.' })) +
      card('About', 'info', row({ act: 'about', title: 'QuietFeed for Samsung TV', detail: 'Version 1.1.0 · Sapphire Glass. Independent, and not affiliated with the supported services.' }) +
        '<p class="sub small">Samsung doesn’t let one app change another, so this app can’t filter YouTube. QuietFeed’s Shorts and ad filters come in the separate YouTube module.</p>');
  };
})();
