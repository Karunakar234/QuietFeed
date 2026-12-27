// The remote: arrows move focus in the direction pressed (Android's rule: prefer what is straight ahead),
// OK selects, holding OK is the second action, Back goes back.
(function () {
  var KEY = { 37: 'left', 38: 'up', 39: 'right', 40: 'down' };
  // Channel up/down is on every Samsung remote; rewind and fast forward are on some.
  var PAGE = { 427: 'up', 428: 'down', 412: 'up', 417: 'down', 33: 'up', 34: 'down' };
  var PLAY = [415, 10252, 179];
  try {
    ['ChannelUp', 'ChannelDown', 'MediaRewind', 'MediaFastForward', 'MediaPlay', 'MediaPlayPause'].forEach(function (k) {
      try { tizen.tvinputdevice.registerKey(k); } catch (e) {}
    });
  } catch (e) {}
  var HOLD_MS = 650;
  var current = null, holdTimer = null, held = false, okDown = false;

  function root() { var o = document.getElementById('overlay'); return o.firstChild ? o : document.getElementById('app'); }
  function items(scope) { return Array.prototype.slice.call((scope || root()).querySelectorAll('[data-f]')); }

  // Layout boxes, not getBoundingClientRect: focus scaling and card tilt must not change where things are.
  function box(el) {
    var x = 0, y = 0, w = el.offsetWidth, h = el.offsetHeight;
    for (var n = el; n && n !== document.body; n = n.offsetParent) {
      x += n.offsetLeft; y += n.offsetTop;
      if (n !== el) { x -= n.scrollLeft; y -= n.scrollTop; }
    }
    return { l: x, t: y, r: x + w, b: y + h };
  }

  // Android's FocusFinder, so the remote feels the same as on Fire TV.
  var side = function (d) { return d === 'left' || d === 'right'; };
  function isAhead(d, s, r) {
    return d === 'left' ? (s.r > r.r || s.l >= r.r) && s.l > r.l : d === 'right' ? (s.l < r.l || s.r <= r.l) && s.r < r.r
      : d === 'up' ? (s.b > r.b || s.t >= r.b) && s.t > r.t : (s.t < r.t || s.b <= r.t) && s.b < r.b;
  }
  function inBeam(d, s, r) { return side(d) ? r.b > s.t && r.t < s.b : r.r > s.l && r.l < s.r; }
  function gap(d, s, r) { return Math.max(0, d === 'left' ? s.l - r.r : d === 'right' ? r.l - s.r : d === 'up' ? s.t - r.b : r.t - s.b); }
  function reach(d, s, r) { return Math.max(1, d === 'left' ? s.l - r.l : d === 'right' ? r.r - s.r : d === 'up' ? s.t - r.t : r.b - s.b); }
  function score(d, s, r) {
    var g = gap(d, s, r), o = side(d) ? (s.t + s.b - r.t - r.b) / 2 : (s.l + s.r - r.l - r.r) / 2;
    return 13 * g * g + o * o;
  }
  function beamWins(d, s, a, b) {
    if (!inBeam(d, s, a) || inBeam(d, s, b)) return false;
    return side(d) || gap(d, s, a) < reach(d, s, b);
  }
  function best(from, list, d) {
    var s = box(from), win = null, at = null;
    list.forEach(function (el) {
      if (el === from) return;
      var r = box(el);
      if (!isAhead(d, s, r) || (side(d) && !inBeam(d, s, r))) return; // the end of a row is an end
      if (!win || beamWins(d, s, r, at) || (!beamWins(d, s, at, r) && score(d, s, r) < score(d, s, at))) { win = el; at = r; }
    });
    return win;
  }

  function reveal(el) {
    var row = el.parentNode;
    while (row && row.className !== undefined && !/\brow-scroll\b/.test(row.className)) row = row.parentNode;
    if (row && row.scrollWidth > row.clientWidth) {
      var a = box(el), r = box(row);
      if (a.l < r.l + 176) row.scrollLeft -= r.l + 176 - a.l;
      else if (a.r > r.r - 176) row.scrollLeft += a.r - (r.r - 176);
    }
    var page = document.querySelector('#app .page');
    if (!page || !page.contains(el)) return;
    var e = box(el), p = box(page), top = e.t - p.t + page.scrollTop;
    if (top < page.clientHeight / 2) page.scrollTop = 0;
    else if (e.t < p.t + 112) page.scrollTop -= p.t + 112 - e.t;
    else if (e.b > p.b - 56) page.scrollTop += e.b - (p.b - 56);
  }

  function focus(el) {
    if (!el) return;
    if (current && current !== el) current.classList.remove('on');
    current = el;
    el.classList.add('on');
    el.focus({ preventScroll: true });
    reveal(el);
  }

  function move(dir) {
    if (!current || !document.body.contains(current)) return focus(items()[0]);
    var page = document.querySelector('#app .page'), inPage = page && page.contains(current) && root().id === 'app';
    var up = dir === 'up' || dir === 'down';
    var next = best(current, inPage ? items(page) : items(), dir);
    if (inPage && up) {
      // Text can't take focus, so a long stretch of it scrolls by half a page first.
      var p = box(page), jump = page.clientHeight / 2, e = next && box(next);
      var far = !next || (dir === 'down' ? e.t > p.b + jump : e.b < p.t - jump);
      if (far) {
        var before = page.scrollTop;
        page.scrollTop += dir === 'down' ? jump : -jump;
        if (page.scrollTop !== before) return;
      }
      if (!next) next = dir === 'up' && document.querySelector('.dock .current') || best(current, items(), dir);
    } else if (!next && dir === 'down' && !inPage && page) next = items(page)[0];
    else if (dir === 'down' && !inPage && page && root().id === 'app') next = items(page)[0] || next;
    if (next) focus(next);
  }

  /** A screenful at a time: the nearest control about three quarters of a screen away. */
  function pageBy(dir) {
    var page = document.querySelector('#app .page');
    if (!page || root().id !== 'app') return;
    var list = items(page), down = dir === 'down';
    if (!list.length) return;
    if (!page.contains(current)) { if (down) focus(list[0]); return; }
    var here = box(current), line = here.t + (down ? 1 : -1) * page.clientHeight * 0.75, pick = null, at = null;
    list.forEach(function (el) {
      var r = box(el);
      if (down ? r.t < line : r.t > line) return;
      if (!at || (down ? r.t < at.t : r.t > at.t) || (r.t === at.t && Math.abs(r.l - here.l) < Math.abs(at.l - here.l))) { pick = el; at = r; }
    });
    focus(pick || list[down ? list.length - 1 : 0]);
  }

  function fire(name) {
    if (!current) return;
    var handler = current[name];
    if (handler) handler.call(current);
  }

  document.addEventListener('keydown', function (e) {
    var dir = KEY[e.keyCode];
    if (dir) { e.preventDefault(); move(dir); return; }
    if (e.keyCode === 13) {
      e.preventDefault();
      if (okDown) return; // key repeat while held
      okDown = true; held = false;
      if (current && current.onhold) holdTimer = setTimeout(function () { held = true; fire('onhold'); }, HOLD_MS);
      return;
    }
    if (PAGE[e.keyCode]) { e.preventDefault(); return pageBy(PAGE[e.keyCode]); }
    if (PLAY.indexOf(e.keyCode) >= 0) { e.preventDefault(); if (!e.repeat) QF.play(); return; }
    if (e.keyCode === 10009 || e.keyCode === 27) { e.preventDefault(); QF.back(); }
  });
  document.addEventListener('keyup', function (e) {
    if (e.keyCode !== 13 || !okDown) return;
    okDown = false;
    clearTimeout(holdTimer);
    if (!held) fire('onpick');
  });
  // Samsung's pointer remotes and mice.
  document.addEventListener('mouseover', function (e) { var el = find(e.target); if (el && el !== current && root().contains(el)) { if (current) current.classList.remove('on'); current = el; el.classList.add('on'); } });
  document.addEventListener('click', function (e) { var el = find(e.target); if (el && root().contains(el)) { focus(el); fire('onpick'); } });
  document.addEventListener('wheel', function (e) { var p = document.querySelector('#app .page'); if (p) p.scrollTop += e.deltaY; });
  function find(n) { while (n && n.getAttribute) { if (n.hasAttribute('data-f')) return n; n = n.parentNode; } return null; }

  QF.focus = focus;
  QF.focused = function () { return current; };
  QF.items = items;
})();
