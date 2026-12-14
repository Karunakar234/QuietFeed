const test = require('node:test');
const assert = require('node:assert/strict');
const { load, tick } = require('./harness');

// Counts document-level querySelectorAll calls whose selector matches `wanted`. Subtree
// queries (element.querySelectorAll) are the cheap scoped path and are intentionally not counted.
function countDocumentQueries(wanted) {
  const counts = { n: 0 };
  const beforeBoot = window => {
    const original = window.Document.prototype.querySelectorAll;
    window.Document.prototype.querySelectorAll = function (selector) {
      if (wanted(selector)) counts.n++;
      return original.call(this, selector);
    };
  };
  return { counts, beforeBoot };
}

const hideRule = (selectors, text) => ({
  platform_id: 'spotify', key: 'hide_upsells', title: 'Hide', action: 'hide',
  selectors, url_patterns: [], text_matches: text, is_pro: false, default_on: true
});
const clickRule = {
  platform_id: 'spotify', key: 'hide_upsells', title: 'Click', action: 'click',
  selectors: ['button'], url_patterns: [], text_matches: ['^Not now$'], is_pro: false, default_on: true
};

test('subtree hide rules alongside a click rule never query the whole document for their selector', async () => {
  const hideSelector = 'section.card';
  const { counts, beforeBoot } = countDocumentQueries(s => s === hideSelector);
  const page = load({
    url: 'https://open.spotify.com/',
    html: '<main></main>',
    rules: [hideRule([hideSelector], ['Advertisement']), clickRule],
    beforeBoot
  });
  await tick();
  counts.n = 0;
  const wrapper = page.document.createElement('section');
  wrapper.className = 'card';
  wrapper.textContent = 'Plain content';
  page.document.querySelector('main').appendChild(wrapper);
  await tick();
  assert.equal(counts.n, 0, 'a subtree-scoped hide rule must not run a document-wide query');
  page.close();
});

test('a click rule inspects the document once per mutation batch, however many nodes it adds', async () => {
  const { counts, beforeBoot } = countDocumentQueries(s => s === 'button');
  const page = load({
    url: 'https://open.spotify.com/',
    html: '<main></main>',
    rules: [hideRule(['article'], ['Suggested']), clickRule],
    beforeBoot
  });
  await tick();
  counts.n = 0;
  const main = page.document.querySelector('main');
  for (let i = 0; i < 20; i++) {
    const item = page.document.createElement('div');
    item.textContent = `Row ${i}`;
    main.appendChild(item);
  }
  await tick();
  assert.equal(counts.n, 1, 'twenty added nodes in one batch should produce one click scan');
  page.close();
});

test('text added to an existing element is checked on that element', async () => {
  const page = load({
    url: 'https://open.spotify.com/',
    html: '<main><section class="card" id="slot"></section></main>',
    rules: [hideRule(['section.card'], ['Advertisement'])]
  });
  await tick();
  const slot = page.document.getElementById('slot');
  assert.ok(!slot.hasAttribute('data-stillfeed-hidden'));
  slot.textContent = 'Advertisement';
  await tick();
  assert.ok(slot.hasAttribute('data-stillfeed-hidden'), 'text completed on an existing element should hide it');
  page.close();
});

test('a :has() text rule still hides the parent when only its child button is added', async () => {
  const selector = 'div:has(> button[aria-label="Close" i])';
  const page = load({
    url: 'https://open.spotify.com/',
    html: '<main><div id="popup"><span>Premium offer</span></div></main>',
    rules: [hideRule([selector], ['^Premium']), clickRule]
  });
  await tick();
  const popup = page.document.getElementById('popup');
  assert.ok(!popup.hasAttribute('data-stillfeed-hidden'));
  const close = page.document.createElement('button');
  close.setAttribute('aria-label', 'Close');
  popup.appendChild(close);
  await tick();
  assert.ok(popup.hasAttribute('data-stillfeed-hidden'), 'the ancestor matched by :has() must still be hidden');
  page.close();
});

test('a removal-only batch does not scan subtree-only hide rules', async () => {
  const hideSelector = 'article';
  const { counts, beforeBoot } = countDocumentQueries(s => s === hideSelector);
  const page = load({
    url: 'https://www.instagram.com/',
    html: '<main><p id="p"></p></main>',
    rules: [hideRule([hideSelector], ['Suggested'])],
    beforeBoot
  });
  await tick();
  counts.n = 0;
  page.document.getElementById('p').remove();
  await tick();
  assert.equal(counts.n, 0, 'a batch that only removes nodes has nothing for a subtree rule to inspect');
  page.close();
});

test('incremental card rendering scans one connected subtree across observer deliveries', async t => {
  const queries = [];
  const page = load({
    url: 'https://open.spotify.com/',
    html: '<main></main>',
    rules: [hideRule(['section.card'], ['Advertisement'])],
    beforeBoot(w) {
      const query = w.Element.prototype.querySelectorAll;
      w.Element.prototype.querySelectorAll = function (selector) {
        if (selector === 'section.card') queries.push(this);
        return query.call(this, selector);
      };
    }
  });
  t.after(page.close);
  await tick();
  queries.length = 0;
  const main = page.document.querySelector('main');
  const wrapper = page.document.createElement('div');
  main.appendChild(wrapper);
  await Promise.resolve();
  wrapper.innerHTML = '<section class="card"></section><span></span>';
  const card = wrapper.firstChild;
  await Promise.resolve();
  card.textContent = 'Advertisement';
  const stale = card.cloneNode(true);
  main.appendChild(stale);
  stale.remove();
  await tick();
  assert.equal(queries.length, 1);
  assert.equal(queries[0], wrapper);
  assert.ok(card.hasAttribute('data-stillfeed-hidden'));
  assert.ok(!stale.hasAttribute('data-stillfeed-counted'));
  assert.equal(page.messages.filter(m => m.type === 'hidden').reduce((n, m) => n + m.count, 0), 1);
});

test('moving a child out of a queued wrapper before the scan preserves both matches', async t => {
  const page = load({
    url: 'https://open.spotify.com/', html: '<main></main>',
    rules: [hideRule(['section.card'], ['Advertisement'])]
  });
  t.after(page.close);
  await tick();
  const main = page.document.querySelector('main');
  const wrapper = page.document.createElement('div');
  main.appendChild(wrapper);
  wrapper.innerHTML = '<section class="card">Advertisement</section>'.repeat(2);
  await Promise.resolve();
  main.appendChild(wrapper.lastChild);
  await tick();
  assert.equal(main.querySelectorAll('[data-stillfeed-hidden]').length, 2);
});

test('a large nested delivery stays scoped instead of scanning the document', async t => {
  const { counts, beforeBoot } = countDocumentQueries(s => s === 'section.card');
  const page = load({
    url: 'https://open.spotify.com/', html: '<main></main>',
    rules: [hideRule(['section.card'], ['Advertisement'])], beforeBoot
  });
  t.after(page.close);
  await tick();
  counts.n = 0;
  const wrapper = page.document.createElement('div');
  page.document.querySelector('main').appendChild(wrapper);
  wrapper.innerHTML = '<span></span>'.repeat(260) + '<section class="card">Advertisement</section>';
  await tick();
  assert.equal(counts.n, 0);
  assert.ok(wrapper.lastChild.hasAttribute('data-stillfeed-hidden'));
});
