const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// WebModel.appExperiencePromptSource and tiktokPromotionSource: the "Get the full experience" pop-ups that block
// Reels are closed with the site's own control, or hidden when there is none / the press is ignored (QF-SOCIAL-058).
const swift = fs.readFileSync(path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'WebModel.swift'), 'utf8');
function extract(open) {
  const start = swift.indexOf(open) + open.length;
  return swift.slice(start, swift.indexOf('"""#', start)).replace(/\\#\((enabled)\)/, 'true');
}
const APP_PROMPT = require('./bundled-script').bundledScript('AppExperiencePrompt');
const TIKTOK = extract('private static func tiktokPromotionSource(_ rules: [FilterRule]) -> String {\n        let enabled = rules.contains { $0.key == "stay_in_quietfeed" }\n        return #"""');

function shut(w) {
  w.requestAnimationFrame = () => 0;
  w.setTimeout = () => 0;
  w.close();
}

function load(url, body, source) {
  const dom = new JSDOM(`<!doctype html><html><head></head><body>${body}</body></html>`,
    { url, runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window;
  w.Element.prototype.getClientRects = function () { return this.hasAttribute('data-quietfeed-app-prompt') || this.hasAttribute('data-quietfeed-tiktok-promotion') ? [] : [{}]; };
  w.Element.prototype.getBoundingClientRect = function () { return { width: 40, height: 40, top: 0, left: 0 }; };
  const events = [];
  for (const el of w.document.querySelectorAll('[id]')) {
    for (const type of ['pointerdown', 'mousedown', 'click']) el.addEventListener(type, () => events.push(`${el.id}:${type}`));
  }
  w.eval(source);
  return { w, events };
}

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

test('Facebook pop-up with a Close control is pressed, not hidden', async () => {
  const { w, events } = load('https://m.facebook.com/reel/1/',
    '<div id="d" role="dialog">Get the full experience <button id="open">Open Facebook</button><button id="x" aria-label="Close"></button></div>', APP_PROMPT);
  await wait(60);
  assert.ok(events.includes('x:pointerdown') && events.includes('x:click'));
  assert.ok(!events.some((e) => e.startsWith('open:')));
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-app-prompt'), false);
  shut(w);
});

test('Facebook reel Log in sheet without a dismiss control is hidden', async () => {
  const { w, events } = load('https://m.facebook.com/reel/1/',
    '<div id="d" role="dialog">Get the full experience <button id="login">Log in</button></div>', APP_PROMPT);
  await wait(60);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-app-prompt'), true);
  assert.deepEqual(events, []);
  shut(w);
});

test('Unrelated Facebook dialogs are left alone', async () => {
  const { w, events } = load('https://m.facebook.com/',
    '<div id="d" role="dialog">Share this post <button id="x">Close</button></div>', APP_PROMPT);
  await wait(60);
  assert.deepEqual(events, []);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-app-prompt'), false);
  shut(w);
});

test('TikTok pop-up is closed with a full press on Not now', async () => {
  const { w, events } = load('https://www.tiktok.com/foryou',
    '<div id="d" role="dialog" aria-label="Get the full app experience"><button id="open">Open TikTok</button><button id="no" aria-label="Not now"></button></div>', TIKTOK);
  await wait(60);
  assert.ok(events.includes('no:pointerdown') && events.includes('no:click'));
  assert.ok(!events.some((e) => e.startsWith('open:')));
  shut(w);
});

test('TikTok pop-up that ignores the press is hidden after 1.5s', async () => {
  const { w } = load('https://www.tiktok.com/foryou',
    '<div id="d" role="dialog" aria-label="Get the full app experience"><button id="open">Open TikTok</button><button id="no" aria-label="Not now"></button></div>', TIKTOK);
  await wait(60);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-tiktok-promotion'), false);
  await wait(1700);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-tiktok-promotion'), true);
  shut(w);
});

test('TikTok backdrop and X beside the card are part of the hidden layer', async () => {
  const { w } = load('https://www.tiktok.com/foryou',
    `<div id="feed"><video></video></div>
     <div id="layer" style="position:fixed"><div id="backdrop"></div><button id="no" aria-label="Not now"></button>
       <div id="d" role="dialog" aria-label="Get the full app experience"><button id="open">Open TikTok</button></div></div>`, TIKTOK);
  await wait(1800);
  assert.equal(w.document.getElementById('layer').hasAttribute('data-quietfeed-tiktok-promotion'), true);
  assert.equal(w.document.getElementById('feed').hasAttribute('data-quietfeed-tiktok-promotion'), false);
  shut(w);
});

test('Facebook never hides a wrapper that holds the reel video', async () => {
  const { w } = load('https://m.facebook.com/reel/1/',
    `<div id="page" style="position:fixed"><video></video>
       <div id="d" role="dialog">Get the full experience <button id="login">Log in</button></div></div>`, APP_PROMPT);
  await wait(60);
  assert.equal(w.document.getElementById('page').hasAttribute('data-quietfeed-app-prompt'), false);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-app-prompt'), true);
  shut(w);
});

test('Facebook reel viewer is centred on a black page only on reel pages', async () => {
  const body = `<div id="frame"><div id="list" style="scroll-snap-type: y mandatory">
    <div id="reel1"><div id="wrap"><video id="v"></video></div></div><div id="reel2"></div></div></div>`;
  const reel = load('https://m.facebook.com/reel/1/', body, APP_PROMPT);
  Object.defineProperty(reel.w.HTMLElement.prototype, 'offsetHeight', { get() { return this.id === 'frame' ? 698 : 0; } });
  await wait(400);
  const frame = reel.w.document.getElementById('frame');
  assert.ok(frame.hasAttribute('data-quietfeed-reel-frame'));
  assert.ok(reel.w.document.documentElement.hasAttribute('data-quietfeed-reel-page'));
  assert.equal(reel.w.document.getElementById('v').style.height, '');
  shut(reel.w);
  const feed = load('https://m.facebook.com/', body, APP_PROMPT);
  await wait(60);
  assert.equal(feed.w.document.getElementById('frame').hasAttribute('data-quietfeed-reel-frame'), false);
  assert.equal(feed.w.document.documentElement.hasAttribute('data-quietfeed-reel-page'), false);
  shut(feed.w);
});

test('Facebook releases a hidden prompt when the provider reuses it for comments', async t => {
  const {w,events}=load('https://m.facebook.com/',
    '<div role="dialog" aria-label="Get the full experience"><span>Log in</span></div>', APP_PROMPT);
  t.after(()=>shut(w));
  const dialog=w.document.querySelector('[role=dialog]');
  await wait(80);
  assert.ok(dialog.hasAttribute('data-quietfeed-app-prompt'));
  dialog.setAttribute('aria-label','Comments');
  await wait(80);
  assert.ok(!dialog.hasAttribute('data-quietfeed-app-prompt'));
  assert.deepEqual(events,[]);
});

for(const [provider,url,script,marker] of [
  ['Facebook','https://m.facebook.com/',APP_PROMPT,'data-quietfeed-app-prompt'],
  ['Instagram','https://www.instagram.com/',APP_PROMPT,'data-quietfeed-app-prompt'],
  ['TikTok','https://www.tiktok.com/',TIKTOK,'data-quietfeed-tiktok-promotion']
]){
  for (const change of ['Sign in', 'Comments', 'editor', 'retargeted button']) {
    test(provider+' stops dismissal when a prompt becomes '+change,async t=>{
      const {w,events}=load(url,
        '<div role="dialog">Get the full app experience Open TikTok<button id="cancel">Not now</button></div>',script);
      t.after(()=>shut(w));
      const button=w.document.getElementById('cancel');
      button.addEventListener('pointerdown',()=>{
        if (change==='editor') button.parentElement.insertAdjacentHTML('beforeend','<textarea>draft</textarea>');
        else if (change==='retargeted button') button.textContent='Sign in';
        else button.parentElement.setAttribute('aria-label',change);
      });
      await wait(90);
      assert.deepEqual(events,['cancel:pointerdown']);
      assert.equal(w.document.querySelector('['+marker+']'),null);
    });
  }
  for (const label of ['Comments','Sign in']) {
    test(provider+' restores a hidden prompt reused for '+label,async t=>{
      const {w,events}=load(url,
        '<div role="dialog">Get the full app experience Open TikTok</div>',script);
      t.after(()=>shut(w));
      const dialog=w.document.querySelector('[role=dialog]');
      await wait(80);
      assert.ok(dialog.hasAttribute(marker));
      dialog.setAttribute('aria-label',label);
      await wait(80);
      assert.ok(!dialog.hasAttribute(marker));
      assert.deepEqual(events,[]);
    });
  }
  test(provider+' leaves a promotion inside a comment editor alone',async t=>{
    const {w,events}=load(url,
      '<div contenteditable="true"><div role="dialog">Get the full app experience Open TikTok<button id="cancel">Close</button></div></div>',script);
    t.after(()=>shut(w));
    await wait(80);
    assert.deepEqual(events,[]);
    assert.equal(w.document.querySelector('['+marker+']'),null);
  });
  test(provider+' keeps editors and media visible even with app promotion text',async t=>{
    const {w,events}=load(url,
      '<div role="dialog">Get the full app experience Open TikTok<form><input><button id="submit">Close</button></form></div>'+
      '<div role="dialog">Get the full app experience Open TikTok<video></video></div>',script);
    t.after(()=>shut(w));
    await wait(80);
    assert.deepEqual(events,[]);
    assert.equal(w.document.querySelector('['+marker+']'),null);
  });
  test(provider+' never dismisses a sibling dialog sharing a fixed layer',async t=>{
    const {w,events}=load(url,
      '<div style="position:fixed"><div role="dialog">Comments<button id="comments">Close</button></div>'+
      '<div role="dialog">Get the full app experience Open TikTok<button id="cancel">Not now</button></div></div>',script);
    t.after(()=>shut(w));
    await wait(80);
    assert.ok(events.includes('cancel:click'));
    assert.ok(!events.some(e=>e.startsWith('comments:')));
    assert.equal(w.document.querySelector('['+marker+']'),null);
  });
}

test('TikTok skips a small unnamed button before the real dismissal control',async t=>{
  const {w,events}=load('https://www.tiktok.com/',
    '<div role="dialog">Get the full app experience Open TikTok<button id="unknown"></button>'+
    '<button id="dismiss">Not now</button></div>',TIKTOK);
  t.after(()=>shut(w));
  await wait(80);
  assert.ok(events.includes('dismiss:click'));
  assert.ok(!events.some(e=>e.startsWith('unknown:')));
});

const {bundledScript}=require('./bundled-script');
const REDDIT='(() => {\n'+bundledScript('ClosedDialog')+'\n'+bundledScript('RedditUnifiedHeader')+'\n})();';
test('Reddit revalidates a recycled menu and restores the header when controls disappear',t=>{
  const {w,events}=load('https://www.reddit.com/',
    '<header><button id="menu" aria-label="Menu"></button><input type="search"></header>',REDDIT);
  t.after(()=>shut(w));
  const header=w.document.querySelector('header');
  assert.ok(header.hasAttribute('data-quietfeed-reddit-header'));
  w.document.getElementById('menu').setAttribute('aria-label','Delete');
  assert.equal(w.__quietfeedRedditHeader.press('menu'),false);
  assert.ok(!header.hasAttribute('data-quietfeed-reddit-header'));
  assert.deepEqual(events,[]);
});

test('Reddit rejects a moved menu and blocks navigation behind an open dialog',t=>{
  const {w,events}=load('https://www.reddit.com/',
    '<header><button id="menu" aria-label="Menu"></button><input type="search"></header>',REDDIT);
  t.after(()=>shut(w));
  w.document.body.insertAdjacentHTML('beforeend','<dialog open>Comments</dialog>');
  assert.equal(w.__quietfeedRedditHeader.press('menu'),false);
  w.document.querySelector('dialog').remove();
  assert.equal(w.__quietfeedRedditHeader.press('menu'),true);
  w.document.body.append(w.document.getElementById('menu'));
  assert.equal(w.__quietfeedRedditHeader.press('menu'),false);
  assert.deepEqual(events,['menu:click']);
});

test('Reddit restores the site header when the menu is disabled or retargeted',t=>{
  const {w,events}=load('https://www.reddit.com/',
    '<header><a id="menu" href="/menu">Menu</a><input type="search"></header>',REDDIT);
  t.after(()=>shut(w));
  const link=w.document.getElementById('menu');
  link.setAttribute('aria-disabled','true');
  assert.equal(w.__quietfeedRedditHeader.press('menu'),false);
  link.removeAttribute('aria-disabled');
  link.href='https://example.org/menu';
  assert.equal(w.__quietfeedRedditHeader.press('menu'),false);
  assert.ok(!link.parentElement.hasAttribute('data-quietfeed-reddit-header'));
  assert.deepEqual(events,[]);
});

test('Reddit menu respects visible comment dialogs and recovers on dismissal',t=>{
  const {w,events}=load('https://www.reddit.com/',
    '<header><button id="menu" aria-label="Menu"></button><input type="search"></header>',REDDIT);
  t.after(()=>shut(w));
  w.document.body.insertAdjacentHTML('beforeend','<div role="dialog"><textarea>draft</textarea></div>');
  assert.equal(w.__quietfeedRedditHeader.press('menu'),false);
  assert.deepEqual(events,[]);
  const dialog=w.document.querySelector('[role="dialog"]');
  dialog.setAttribute('aria-modal','true');
  dialog.hidden=true;
  assert.equal(w.__quietfeedRedditHeader.press('menu'),true);
  assert.deepEqual(events,['menu:click']);
});

test('Reddit header waits for a fading comments sheet to stop accepting taps',t=>{
  const {w,events}=load('https://www.reddit.com/',
    '<header><button id="menu" aria-label="Menu"></button><input type="search"></header>'+
    '<div role="dialog" aria-label="Comments" style="opacity:0"></div>',REDDIT);
  t.after(()=>shut(w));
  assert.equal(w.__quietfeedRedditHeader.press('menu'),false);
  assert.deepEqual(events,[]);
  w.document.querySelector('[role="dialog"]').style.pointerEvents='none';
  assert.equal(w.__quietfeedRedditHeader.press('menu'),true);
  assert.deepEqual(events,['menu:click']);
});

test('Reddit header checks whether a transparent comments wrapper still accepts taps',t=>{
  const {w,events}=load('https://www.reddit.com/',
    '<header><button id="menu" aria-label="Menu"></button><input type="search"></header>'+
    '<section style="opacity:0"><div role="dialog" aria-label="Comments" style="pointer-events:auto"></div></section>',REDDIT);
  t.after(()=>shut(w));
  assert.equal(w.__quietfeedRedditHeader.press('menu'),false);
  assert.deepEqual(events,[]);
  const dialog=w.document.querySelector('[role="dialog"]');
  dialog.parentElement.style.pointerEvents='none';
  dialog.style.pointerEvents='none';
  assert.equal(w.__quietfeedRedditHeader.press('menu'),true);
  assert.deepEqual(events,['menu:click']);
});
