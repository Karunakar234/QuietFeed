// Opens a platform's own TV app. The installed app is found by name first, because the ids differ between
// regions and TV years; then the known ids; then, for social sites, the TV's web browser.
(function () {
  var BROWSER = 'org.tizen.browser';
  var installed = null;

  function simple(name) { return String(name).toLowerCase().replace(/[^a-z0-9+]/g, ''); }

  function list(done) {
    if (installed) return done(installed);
    var answered = false;
    function finish(apps) { if (answered) return; answered = true; if (apps.length) installed = apps; done(apps); }
    try {
      tizen.application.getAppsInfo(function (apps) { finish(apps); }, function () { finish([]); });
      setTimeout(function () { finish([]); }, 2500);
    } catch (e) { finish([]); }
  }

  function byName(apps, p) {
    var wanted = p.names.map(simple);
    for (var w = 0; w < wanted.length; w++) for (var i = 0; i < apps.length; i++) if (simple(apps[i].name) === wanted[w]) return apps[i].id;
    return null;
  }

  function tryIds(ids, ok, fail) {
    if (!ids.length) return fail();
    var next = function () { tryIds(ids.slice(1), ok, fail); };
    try { tizen.application.launch(ids[0], ok, next); } catch (e) { next(); }
  }

  function browse(url, ok, fail) {
    try {
      var control = new tizen.ApplicationControl('http://tizen.org/appcontrol/operation/view', url);
      tizen.application.launchAppControl(control, BROWSER, ok, fail);
    } catch (e) { fail(); }
  }

  /** done(null) when something opened, or done(message) to show. */
  QF.launch = function (p, done) {
    if (!window.tizen || !tizen.application) return done('Opening apps works only on the TV.');
    list(function (apps) {
      var found = byName(apps, p);
      tryIds((found ? [found] : []).concat(p.apps), function () { done(null); }, function () {
        installed = null; // it may be installed before the next try
        var missing = 'Install ' + p.name + ' from Samsung Apps, then open it from QuietFeed.';
        if (p.web) browse(p.web, function () { done(null); }, function () { done('The TV couldn’t open ' + p.name + '.'); });
        else if (p.id === 'youtube_music') QF.launch(QF.platform('youtube'), done); // it lives inside YouTube's TV app
        else done(missing);
      });
    });
  };
})();
