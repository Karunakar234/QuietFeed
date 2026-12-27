// Everything QuietFeed keeps, in this TV's own storage. Nothing leaves the TV.
(function () {
  var KEY = 'quietfeed';
  var MAX_OPENS = 1500;
  var data;

  function blank() { return { onboarded: false, enabled: {}, favorites: {}, opens: [], blocks: true, focus: null, glass: 1, reduced: false, hidden: {} }; }
  function load() {
    data = blank();
    try {
      var saved = JSON.parse(localStorage.getItem(KEY) || '{}');
      for (var k in data) if (saved && typeof saved[k] === typeof data[k] && saved[k] !== undefined) data[k] = saved[k];
      if (saved && saved.focus) data.focus = saved.focus;
      if (!Array.isArray(data.opens)) data.opens = [];
    } catch (e) { data = blank(); }
  }
  function save() { try { localStorage.setItem(KEY, JSON.stringify(data)); } catch (e) {} }
  load();

  function midnight(time) { var d = new Date(time); d.setHours(0, 0, 0, 0); return d; }

  QF.store = {
    get: function (key) { return data[key]; },
    set: function (key, value) { data[key] = value; save(); },
    flag: function (group, id) { return !!data[group][id]; },
    setFlag: function (group, id, on) { if (on) data[group][id] = true; else delete data[group][id]; save(); },
    reset: function () { data = blank(); save(); },

    /** Enabled platforms, starred ones first. */
    enabled: function () {
      var on = QF.platforms.filter(function (p) { return data.enabled[p.id]; });
      return on.filter(function (p) { return data.favorites[p.id]; }).concat(on.filter(function (p) { return !data.favorites[p.id]; }));
    },

    // Opens: which platform and when. Samsung doesn't tell an app what happens after it opens another one.
    recordOpen: function (id) { data.opens = data.opens.concat([[id, Date.now()]]).slice(-MAX_OPENS); save(); },
    clearOpens: function () { data.opens = []; save(); },
    /** Most recently opened platforms, newest first, each once: [platform, time]. */
    recent: function () {
      var seen = {}, list = [];
      for (var i = data.opens.length - 1; i >= 0; i--) {
        var id = data.opens[i][0], p = QF.platform(id);
        if (p && data.enabled[id] && !seen[id]) { seen[id] = true; list.push([p, data.opens[i][1]]); }
      }
      return list;
    },
    since: function (range) {
      var d = midnight(Date.now());
      if (range === 'week') d.setDate(d.getDate() - (d.getDay() + 6) % 7);
      if (range === 'month') d.setDate(1);
      if (range === 'all') return 0;
      return d.getTime();
    },
    opensIn: function (range) { var from = this.since(range); return data.opens.filter(function (o) { return o[1] >= from; }); },
    /** [day, count] for every day of the range up to today, at most 31 days. */
    daily: function (range) {
      var opens = this.opensIn(range), counts = {}, days = [], today = midnight(Date.now());
      opens.forEach(function (o) { var k = midnight(o[1]).getTime(); counts[k] = (counts[k] || 0) + 1; });
      var first = midnight(range === 'all' ? Math.min(opens.length ? opens[0][1] : Date.now(), new Date(today.getFullYear(), today.getMonth(), today.getDate() - 6).getTime()) : this.since(range));
      var limit = new Date(today.getFullYear(), today.getMonth(), today.getDate() - 30);
      if (first < limit) first = limit;
      for (var d = first; d <= today; d = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1)) days.push([d.getTime(), counts[d.getTime()] || 0]);
      return days;
    },

    // Focus session: kept as its end time, so it survives the app being closed.
    focus: {
      active: function () { return !!data.focus && data.focus.end > Date.now(); },
      paused: function () { return !!data.focus && data.focus.left > 0; },
      blocking: function () { return this.active() && data.blocks; },
      left: function () { return !data.focus ? 0 : this.paused() ? data.focus.left : Math.max(0, data.focus.end - Date.now()); },
      part: function () { return data.focus ? this.left() / data.focus.length : 0; },
      start: function (minutes) { data.focus = { length: minutes * 60000, end: Date.now() + minutes * 60000, left: 0 }; save(); },
      pause: function () { if (this.active()) { data.focus = { length: data.focus.length, end: 0, left: this.left() }; save(); } },
      resume: function () { if (this.paused()) { data.focus = { length: data.focus.length, end: Date.now() + data.focus.left, left: 0 }; save(); } },
      stop: function () { data.focus = null; save(); }
    }
  };
})();
