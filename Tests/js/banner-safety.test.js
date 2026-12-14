const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

for (const id of ['hbo_max', 'disney_plus', 'hulu', 'paramount_plus', 'peacock']) {
  test(id + ': banner filter protects media, controls and dialogs', async () => {
    const page = load({ url: 'https://example.com/', rules: defaultRules(id), html:
      '<aside id="banner" aria-label="Advertisement">Promotion</aside>' +
      '<section id="player" aria-label="Advertisement"><video></video></section>' +
      '<button id="control" aria-label="Advertisement">Ad control</button>' +
      '<div id="dialog" role="dialog" aria-label="Sponsored">Dialog</div>' });
    try {
      await tick(150);
      const hidden = id => page.document.getElementById(id).hasAttribute('data-stillfeed-hidden');
      assert.equal(hidden('banner'), true);
      for (const id of ['player','control','dialog']) assert.equal(hidden(id), false);
      const banner = page.document.getElementById('banner');
      banner.append(page.document.createElement('video'));
      await tick(150);
      assert.equal(hidden('banner'), false);
      banner.querySelector('video').remove();
      await tick(150);
      assert.equal(hidden('banner'), true);
      banner.setAttribute('aria-label', 'Programme information');
      await tick(150);
      assert.equal(hidden('banner'), false);
      banner.setAttribute('aria-label', 'Sponsored');
      await tick(150);
      assert.equal(hidden('banner'), true);
      page.window.__stillfeed.update(defaultRules(id, { block_ad_banners: false }));
      await tick(150);
      assert.equal(hidden('banner'), false);
    } finally { page.close(); }
  });
}

test('banner observer follows filter toggles without a reload', async () => {
  const id = 'hulu';
  const page = load({ url: 'https://www.hulu.com/', rules: defaultRules(id, { block_ad_banners: false }),
    html: '<aside id="banner" aria-label="Programme information">Promotion</aside>' });
  try {
    const banner = page.document.getElementById('banner');
    page.window.__stillfeed.update(defaultRules(id));
    await tick(150);
    banner.setAttribute('aria-label', 'Advertisement');
    await tick(150);
    assert.equal(banner.hasAttribute('data-stillfeed-hidden'), true);
    page.window.__stillfeed.update(defaultRules(id, { block_ad_banners: false }));
    await tick(150);
    assert.equal(banner.hasAttribute('data-stillfeed-hidden'), false);
  } finally { page.close(); }
});

const expansion = {
  aha:'Recommended movies', etv_win:'Recommended shows', sun_nxt:'You may also like', zee5:'Recommended for you',
  apple_tv:'More like this', tubi:'Recommended movies', pluto_tv:'You may also like', crunchyroll:'More like this',
  pandora:'Recommended stations', amazon_music:'Playlists for you', twitch:'Recommended live channels'
};
const { RULESET } = require('./harness');
const enabled = id => defaultRules(id, {hide_recommendation_rows:true});
const marked = (p,id) => p.document.getElementById(id).getAttribute('data-stillfeed-hidden');
for (const [id,label] of Object.entries(expansion)) {
  test(id + ': independent banner and recommendation switches restore the same page',async()=>{
    const rules=defaultRules(id);
    assert.equal(rules.filter(r=>r.key==='block_ad_banners').length,1);
    assert.equal(rules.some(r=>r.key==='hide_recommendation_rows'),false);
    const url=RULESET.platforms.find(p=>p.id===id).base_url;
    const p=load({url,rules,html:
      '<aside aria-label="Sponsored" id="banner">Ad</aside>'+
      '<section id="row"><h2>'+label+'</h2><a href="/watch/1">Title</a></section>'+
      '<section id="saved"><h2>My List</h2><a href="/watch/2">'+label+'</a></section>'});
    try {
      const row=p.document.getElementById('row');
      await tick(105);
      assert.equal(marked(p,'banner'),'block_ad_banners');
      assert.equal(marked(p,'row'),null);
      p.window.__stillfeed.update(defaultRules(id,{hide_recommendation_rows:true,block_ad_banners:false}));
      await tick(105);
      assert.equal(marked(p,'banner'),null);
      assert.equal(marked(p,'row'),'hide_recommendation_rows');
      assert.equal(marked(p,'saved'),null);
      p.window.__stillfeed.update([]);
      await tick(105);
      assert.equal(marked(p,'row'),null);
      assert.equal(p.document.getElementById('row'),row);
      assert.equal(row.querySelector('a').getAttribute('href'),'/watch/1');
    } finally {p.close()}
  });
}
test('Twitch recycles a recommendation shelf into a following list, then a live player',async()=>{
  const p=load({url:'https://www.twitch.tv/',rules:enabled('twitch'),
    html:'<section id="row" aria-labelledby="label"><div><h2 id="label">Recommended channels</h2></div></section>'});
  try {
    await tick(110);
    const row=p.document.getElementById('row'), label=p.document.getElementById('label').firstChild;
    assert.equal(marked(p,'row'),'hide_recommendation_rows');
    label.data='Following';
    await tick(110);
    assert.equal(marked(p,'row'),null);
    label.data=' RECOMMENDED   CHANNELS ';
    await tick(110);
    assert.equal(marked(p,'row'),'hide_recommendation_rows');
    row.append(p.document.createElement('video'));
    await tick(110);
    assert.equal(marked(p,'row'),null);
    assert.equal(p.messages.filter(m=>m.type==='hidden').reduce((sum,m)=>sum+m.count,0),1);
  } finally {p.close()}
});
test('recommendations stay visible in search, account and personal library routes without a DOM change',async()=>{
  const p=load({url:'https://music.amazon.com/',rules:enabled('amazon_music'),
    html:'<div role="region" aria-label="Playlists for you" id="row"><a href="/album">Album</a></div>'});
  try {
    await tick(110);
    assert.equal(marked(p,'row'),'hide_recommendation_rows');
    for(const path of ['/search/a','/my/library','/collection','/saved','/account','/history']){
      p.window.history.pushState({},'',path);
      await tick(110);
      assert.equal(marked(p,'row'),null,path);
    }
    p.window.history.replaceState({},'','/');
    await tick(110);
    assert.equal(marked(p,'row'),'hide_recommendation_rows');
  } finally {p.close()}
});
test('guards preserve embedded players, editors, account actions, navigation and mixed shelves',async()=>{
  const controls=['<form></form>','<iframe></iframe>','<button>Play</button>','<div role="slider"></div>',
    '<nav></nav>','<input>','<audio></audio>','<dialog open></dialog>','<div contenteditable></div>'];
  const p=load({url:'https://tubitv.com/',rules:enabled('tubi'),html:
    controls.map(html=>'<section aria-label="More like this">'+html+'</section><aside aria-label="Sponsored">'+html+'</aside>').join('')+
    '<section aria-label="More like this"><a href="/sign-in">Sign In</a></section>'+
    '<section><h2>Saved</h2><span>Recommended for you</span></section>'+
    '<section aria-label="More like this"><section>Watchlist</section></section>'+
    '<aside aria-label="Advertisement"><a href="/sign-in">Sign In</a></aside>'+
    '<nav><section aria-label="Recommended for you"></section></nav>'+
    '<div data-testid="player"><div class="ad-banner"></div></div>'});
  try {
    await tick(120);
    assert.equal(p.document.querySelectorAll('[data-stillfeed-hidden]').length,0);
  } finally {p.close()}
});

test('a focused row is protected until focus moves and mixed headings stay accessible',async()=>{
  const p=load({url:'https://www.crunchyroll.com/',rules:enabled('crunchyroll'),
    html:'<section id="row"><h2>More Like This</h2><a id="link" href="/watch">Watch</a></section>'+
      '<section id="mixed"><h2>More like this</h2><h2>My list</h2></section><button id="other">Back</button>'});
  try {
    p.document.getElementById('link').focus();
    await tick(120);
    assert.equal(marked(p,'row'),null);
    assert.equal(marked(p,'mixed'),null);
    p.document.getElementById('other').focus();
    await tick(120);
    assert.equal(marked(p,'row'),'hide_recommendation_rows');
  } finally {p.close()}
});
test('unrelated mutations avoid whole-page banner and recommendation scans',async()=>{
  const p=load({url:'https://tv.apple.com/',rules:enabled('apple_tv'),
    html:'<section aria-label="More like this"></section><div id="clock">0:01</div>'});
  try {
    await tick(120);
    const original=p.document.querySelectorAll.bind(p.document);
    let scans=0;
    p.document.querySelectorAll=selector=>{
      if(selector.includes('block_ad_banners')||selector.includes('hide_recommendation_rows')) scans++;
      return original(selector);
    };
    const clock=p.document.getElementById('clock');
    clock.firstChild.data='0:02';
    clock.className='playing';
    await tick(120);
    assert.equal(scans,0);
  } finally {p.close()}
});
