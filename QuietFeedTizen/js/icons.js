// Line symbols on a 24-unit grid and the drawn platform marks, matching the iPhone and Fire TV apps.
(function () {
  var S = {
    home: '<path d="M3 11l9-7.5 9 7.5M5.5 9.5V20H10v-5.500h4V20h4.500V9.500"/>',
    shield: '<path d="M12 2.800l7.800 2.800v5.800c0 5.200-3.400 8.400-7.800 10-4.400-1.600-7.800-4.800-7.800-10V5.600zM8.600 12l2.600 2.600 4.400-5"/>',
    chart: '<g fill="currentColor" stroke="none"><rect x="4" y="13" width="3" height="7" rx="1"/><rect x="10.500" y="8" width="3" height="12" rx="1"/><rect x="17" y="4" width="3" height="16" rx="1"/></g>',
    library: '<rect x="3" y="9" width="18" height="11.500" rx="2.600"/><path d="M5.500 6.200h13M8 3.400h8"/><path fill="currentColor" d="M10.500 12.400v4.800l4.100-2.400z"/>',
    gear: '<circle cx="12" cy="12" r="3.100"/><circle cx="12" cy="12" r="7"/><path d="M12 2.600v2M12 19.400v2M2.600 12h2M19.400 12h2M5.350 5.350l1.420 1.420M17.230 17.230l1.420 1.420M5.350 18.650l1.420-1.420M17.230 6.770l1.420-1.420"/>',
    play: '<path fill="currentColor" d="M7.500 5v14l11-7z"/>',
    pause: '<g fill="currentColor" stroke="none"><rect x="6.500" y="5" width="3.500" height="14" rx="1.200"/><rect x="14" y="5" width="3.500" height="14" rx="1.200"/></g>',
    sparkle: '<path fill="currentColor" stroke="none" d="M12 3q1 8 9 9-8 1-9 9-1-8-9-9 8-1 9-9z"/>',
    playRect: '<rect x="3" y="5" width="18" height="14" rx="3"/><path fill="currentColor" d="M10.200 9.400v5.200l4.400-2.600z"/>',
    headphones: '<path d="M4 15v-3a8 8 0 0 1 16 0v3"/><g fill="currentColor" stroke="none"><rect x="3.400" y="14" width="4.200" height="6.400" rx="1.800"/><rect x="16.400" y="14" width="4.200" height="6.400" rx="1.800"/></g>',
    people: '<circle cx="9" cy="8.200" r="3.400"/><path d="M2.600 19.800a6.400 6.200 0 0 1 12.800 0M15.900 5.100a3.100 3.100 0 0 1 .6 6.100M17.200 13.900a5.500 6 0 0 1 4.200 5.900"/>',
    moon: '<path fill="currentColor" stroke="none" d="M14.500 3.400C4 3.600 1.500 15 9.500 19.400c4.100 2.200 8.900.6 10.900-3.200C13 17 9.600 9.600 14.500 3.400z"/>',
    check: '<path d="M5 12.600l5 4.800 9-10.600"/>', chevron: '<path d="M9.500 5.500L16 12l-6.500 6.500"/>',
    grid: '<rect x="4" y="4" width="6.500" height="6.500" rx="1.800"/><rect x="13.500" y="4" width="6.500" height="6.500" rx="1.800"/><rect x="4" y="13.500" width="6.500" height="6.500" rx="1.800"/><rect x="13.500" y="13.500" width="6.500" height="6.500" rx="1.800"/>',
    tv: '<rect x="3" y="4.500" width="18" height="12" rx="2.600"/><path d="M8.500 20h7"/>',
    film: '<rect x="3.500" y="5" width="17" height="14" rx="2"/><path d="M7.600 5v14M16.400 5v14M7.600 12h8.800"/>',
    live: '<circle cx="12" cy="12" r="2" fill="currentColor" stroke="none"/><path d="M15.200 8.200a5 5 0 0 1 0 7.600M8.800 8.200a5 5 0 0 0 0 7.600M18.400 5.600a9 9 0 0 1 0 12.800M5.600 5.600a9 9 0 0 0 0 12.800"/>',
    music: '<g fill="currentColor" stroke="none"><circle cx="7.400" cy="17.400" r="2.700"/><circle cx="16.800" cy="15.600" r="2.700"/></g><path d="M9.400 17V6.400l9.400-2v11"/>',
    timer: '<circle cx="12" cy="13.400" r="7.600"/><path d="M12 9.400v4l2.800 1.600M9.600 2.800h4.800"/>',
    stack: '<rect x="3.500" y="9" width="17" height="11" rx="2.400"/><path d="M6 6h12M8.500 3.200h7"/>',
    info: '<circle cx="12" cy="12" r="8.600"/><path d="M12 11.400v4.800M12 7.900v.1"/>',
    minus: '<circle cx="12" cy="12" r="8.600"/><path d="M8.400 12h7.200"/>',
    star: '<path fill="currentColor" stroke="none" d="M12 3.200l2.700 5.700 6.200.8-4.500 4.300 1.100 6.200L12 17.200l-5.500 3 1.100-6.200-4.500-4.300 6.200-.8z"/>',
    trash: '<path d="M4.400 6.400h15.200M9.400 6.400V3.600h5.200v2.800M6.200 6.400l1 14h9.600l1-14M10.400 10.400v6M13.600 10.400v6"/>',
    drop: '<path d="M12 3c-4 5.400-6.400 8.400-6.400 11.600 0 8.400 12.800 8.400 12.800 0C18.400 11.400 16 8.400 12 3z"/>'
  };
  QF.icon = function (name, size, color) {
    return '<svg class="sym" width="' + size + '" height="' + size + '" viewBox="0 0 24 24" style="' + (color ? 'color:' + color : '') +
      '" fill="none" stroke="currentColor" stroke-width="1.900" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + S[name] + '</svg>';
  };

  function word(value, fill, size, y) {
    // textLength keeps long marks (hulu, prime) inside the tile whatever font the TV uses.
    var fit = value.length > 2 ? ' textLength="' + Math.min(80, value.length * size * 0.56) + '" lengthAdjust="spacingAndGlyphs"' : '';
    return '<text x="50" y="' + (y || 50 + size * 0.36) + '" text-anchor="middle" font-size="' + size + '" font-weight="900" fill="' + fill + '"' + fit + '>' + value + '</text>';
  }
  var note = function (c, d) { return '<g transform="translate(' + d + ' ' + d + ')"><circle cx="42" cy="68" r="12" fill="' + c + '"/><path d="M50 68V25q4 17 20 17" fill="none" stroke="' + c + '" stroke-width="9" stroke-linecap="round"/></g>'; };
  var M = {
    youtube: ['#f00', '<rect x="19" y="28" width="62" height="44" rx="12" fill="#fff"/><path d="M42 39v22l19-11z" fill="#f00"/>'],
    youtube_music: ['#0f0f0f', '<circle cx="50" cy="50" r="38" fill="#f00"/><circle cx="50" cy="50" r="22" fill="none" stroke="#fff" stroke-width="4.500"/><path d="M44 41v18l15-9z" fill="#fff"/>'],
    spotify: ['#000', '<circle cx="50" cy="50" r="36" fill="#1fd661"/><g transform="rotate(6 50 50)" fill="none" stroke="#000" stroke-width="6" stroke-linecap="round"><path d="M29 40q21-7 42 2M32 51q18-7 36 2M36 61q14-7 28 2"/></g>'],
    instagram: ['url(#qfig)', '<defs><linearGradient id="qfig" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#af52de"/><stop offset=".5" stop-color="#ff2d55"/><stop offset="1" stop-color="#ff9500"/></linearGradient></defs><rect x="19" y="19" width="62" height="62" rx="19" fill="none" stroke="#fff" stroke-width="7"/><circle cx="50" cy="50" r="16" fill="none" stroke="#fff" stroke-width="6"/><circle cx="70" cy="30" r="4.500" fill="#fff"/>'],
    facebook: ['#0866ff', word('f', '#fff', 92, 92)],
    x: ['#000', '<path d="M28 27h13l31 46H59z" fill="none" stroke="#fff" stroke-width="5"/><path d="M70 27L53 47M46 54L29 73" stroke="#fff" stroke-width="6"/>'],
    threads: ['#000', word('@', '#fff', 66, 70)],
    tiktok: ['#000', note('#26f5f0', -2.5) + note('#ff2b54', 2.5) + note('#fff', 0)],
    linkedin: ['#0a66c2', word('in', '#fff', 58)],
    reddit: ['#ff4500', '<path d="M50 40l8-20" stroke="#fff" stroke-width="4.500"/><g fill="#fff"><circle cx="61" cy="20" r="6"/><circle cx="25" cy="48" r="7"/><circle cx="75" cy="48" r="7"/><ellipse cx="50" cy="58" rx="29" ry="20"/></g><g fill="#ff4500"><circle cx="39" cy="55" r="5"/><circle cx="61" cy="55" r="5"/><rect x="40" y="66" width="20" height="3.500" rx="1.700"/></g>'],
    pandora: ['#fff', word('P', '#0d8cf2', 62)], netflix: ['#000', word('N', '#e60a14', 64)], amazon_prime: ['#fff', word('prime', '#1aa8f0', 29)],
    hbo_max: ['#000', word('HBO', '#fff', 36)], disney_plus: ['#034a57', word('D+', '#fff', 48)], hulu: ['#000', word('hulu', '#1ce885', 36)],
    paramount_plus: ['#0059ff', word('P+', '#fff', 48)],
    peacock: ['#000', word('P', '#fff', 52, 60) + ['#ffcc00', '#ff9500', '#ff3b30', '#af52de', '#007aff', '#34c759'].map(function (c, i) { return '<circle cx="' + (20 + i * 12) + '" cy="78" r="4.500" fill="' + c + '"/>'; }).join('')],
    aha: ['#ff6600', word('aha', '#fff', 38)], etv_win: ['#ed1c24', word('ETV', '#fff', 36)], sun_nxt: ['#ff8c0d', word('SUN', '#fff', 34)],
    apple_tv: ['#000', '<rect x="18" y="26" width="64" height="42" rx="8" fill="none" stroke="#fff" stroke-width="6"/><rect x="36" y="75" width="28" height="5" fill="#fff"/>' + word('tv', '#fff', 28, 56)],
    tubi: ['#ffd61a', word('tubi', '#000', 36)], pluto_tv: ['#fad91a', word('P', '#000', 62)], zee5: ['#8229db', word('Z5', '#fff', 46)],
    amazon_music: ['#0d1a33', note('#26d9d9', 0)],
    twitch: ['#9145ff', '<rect x="22" y="24" width="56" height="42" rx="12" fill="#fff"/><path d="M32 60v20l20-16z" fill="#fff"/>'],
    crunchyroll: ['#f57521', word('CR', '#fff', 44)]
  };
  QF.brand = function (id, size) {
    var m = M[id];
    return '<svg class="brand" width="' + size + '" height="' + size + '" viewBox="0 0 100 100" aria-hidden="true"><rect width="100" height="100" rx="24" fill="' + m[0] + '"/>' + m[1] + '</svg>';
  };
})();
