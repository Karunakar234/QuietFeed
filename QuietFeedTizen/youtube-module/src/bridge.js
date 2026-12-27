// What the native side does on Fire TV: keeps switches, history and saves, and receives the scripts' messages.
(function () {
  var KEY = 'quietfeed.youtube';
  var ID = /^[A-Za-z0-9_-]{11}$/;
  var data = { hideShorts: true, skipAds: true, history: [], saved: [] };
  // Kept from before the page's scripts run: History.js and the engine wrap JSON.parse later.
  try {
    var saved = JSON.parse(localStorage.getItem(KEY) || '{}');
    for (var k in data) if (saved && typeof saved[k] === typeof data[k] && Array.isArray(saved[k]) === Array.isArray(data[k])) data[k] = saved[k];
  } catch (e) {}
  try {
    var pending = JSON.parse(sessionStorage.getItem('__qfPending') || 'null');
    sessionStorage.removeItem('__qfPending');
    if (pending && ID.test(pending.v) && pending.t > 0) window.__qfResume = pending;
  } catch (e) {}
  function save() { try { localStorage.setItem(KEY, JSON.stringify(data)); } catch (e) {} }
  function without(list, id) { return list.filter(function (v) { return v.id !== id; }); }

  var store = window.__qfStore = {
    current: null,
    get: function (key) { return data[key]; },
    set: function (key, value) { data[key] = value; save(); },
    /** Started, not nearly finished, and long enough to be worth resuming. */
    resumable: function () { return data.history.filter(function (v) { return v.d > 60 && v.t >= 10 && v.t / v.d < 0.95; }); },
    isSaved: function (id) { return data.saved.some(function (v) { return v.id === id; }); },
    toggleSaved: function (v) { data.saved = store.isSaved(v.id) ? without(data.saved, v.id) : [v].concat(data.saved).slice(0, 200); save(); },
    clearHistory: function () { data.history = []; save(); }
  };

  function receive(m) {
    if (m.type === 'idle') { store.current = null; return; }
    if (m.type !== 'playback' || !ID.test(m.v)) return;
    var known = data.history.filter(function (v) { return v.id === m.v; })[0] || {};
    store.current = { id: m.v, title: m.title || known.title || '', by: m.author || known.by || '', t: m.t || 0, d: m.d || 0 };
    data.history = [store.current].concat(without(data.history, m.v)).slice(0, 40);
    save();
  }
  try {
    if (!window.webkit) window.webkit = {};
    window.webkit.messageHandlers = { stillfeed: { postMessage: receive } };
  } catch (e) {}
})();
