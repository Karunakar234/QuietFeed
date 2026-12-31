const test=require('node:test');
const assert=require('node:assert/strict');
const {JSDOM}=require('jsdom');
const {bundledScript}=require('./bundled-script');
const script=bundledScript('ClosedDialog')+'\n'+bundledScript('YouTubeSearchResults');
const page='https://m.youtube.com/results?search_query=coffee';
function read(html, includeShorts=false, url=page) {
  const {window:w}=new JSDOM(html,{url,runScripts:'outside-only'});
  try {
    w.HTMLElement.prototype.getClientRects=()=>[{}];
    w.HTMLElement.prototype.getBoundingClientRect=function(){return {bottom:this.hasAttribute("data-past")?-10:20};};
    const before=w.document.body.innerHTML;
    const result=w.eval('(function(includeShorts){'+script+'})')(includeShorts);
    assert.equal(w.document.body.innerHTML,before);
    return JSON.parse(JSON.stringify(result));
  } finally { w.close(); }
}
const card=(href='/watch?v=a1234567890',age='2 weeks ago',badge='1:04:20')=>
  '<ytm-video-renderer><a href="'+href+'"><h3>How to brew</h3></a><a href="/@coffee">Cafe</a>'+
  '<span class="media-item-byline">30K views · '+age+'</span><span class="badge-shape-wiz__text">'+badge+'</span></ytm-video-renderer>';
test('loaded search rows keep order, deduplicate, and omit tracking URLs',()=>{
  const rows=read(card('/watch?v=a1234567890&si=private')+card()+card('/watch?v=b1234567890','3 hours ago','4:00'));
  assert.deepEqual(rows,[{kind:'video',key:'a1234567890',title:'How to brew',creator:'Cafe',seconds:3860,days:14},
    {kind:'video',key:'b1234567890',title:'How to brew',creator:'Cafe',seconds:240,days:0}]);
});
test('channel, playlist, live and opt-in Shorts have distinct types',()=>{
  const html='<ytm-channel-renderer><a href="/@creator"><h3>Creator</h3></a></ytm-channel-renderer>'+
    card('/playlist?list=PL_123')+card('/watch?v=b1234567890','5 days ago','LIVE')+card('/shorts/z1234567890');
  assert.deepEqual(read(html).map(r=>r.kind),['channel','playlist','live']);
  assert.deepEqual(read(html,true).map(r=>r.kind),['channel','playlist','live','short']);
  for(const row of read(html)) assert.deepEqual([row.days,row.seconds],[null,null]);
});
test('age and duration do not guess at absent or malformed labels',()=>{
  for(const [label,days] of [['a minute ago',0],['1 day ago',1],['3 months ago',90],['1 year ago',365],['unknown',null]]) {
    const row=read(card(undefined,label,'1:88:07'))[0];
    assert.equal(row.days,days);
    assert.equal(row.seconds,null);
  }
  const iso=new Date(Date.now()-3.25*86400000).toISOString();
  assert.equal(read(card(undefined,'<time datetime="'+iso+'"></time>'))[0].days,3);
});
test('skips foreign, ambiguous and invalid links and promotional or hidden cards',()=>{
  for(const href of ['https://youtube.com.example.org/watch?v=a1234567890','https://user@youtube.com/watch?v=a1234567890',
    '/watch?v=a1234567890&v=a1234567890','/watch?v=bad','/playlist?list=../abc','/shorts/a1234567890/edit']) {
    assert.deepEqual(read(card(href),true),[]);
  }
  for(const attr of ['hidden','inert','aria-hidden="true"','data-ad']) assert.deepEqual(read('<div '+attr+'>'+card()+'</div>'),[]);
  assert.deepEqual(read('<ytm-ad-slot-renderer>'+card()+'</ytm-ad-slot-renderer>'),[]);
});
test('only reads search result pages and yields to modal and password fields',()=>{
  for(const url of ['https://m.youtube.com/','https://music.youtube.com/results?search_query=a',page+'&search_query=two',
    'https://m.youtube.com/results','https://m.youtube.com/account']) assert.deepEqual(read(card(),true,url),[]);
  for(const html of ['<dialog open></dialog>','<input type="password">']) assert.deepEqual(read(html+card()),[]);
});
test('large result sets are bounded',()=>{
  assert.equal(read(Array.from({length:105},(_,i)=>card('/watch?v='+String(i).padStart(11,'0'))).join('')).length,100);
});
test('refreshing after scrolling a long results page reaches later cards',()=>{
  const html=Array.from({length:110},(_,i)=>card('/watch?v='+String(i).padStart(11,'0')).replace('<ytm-video-renderer>',i<101?'<ytm-video-renderer data-past>':'<ytm-video-renderer>')).join('');
  const rows=read(html);
  assert.equal(rows.length,9);
  assert.equal(rows[0].key,'00000000101');
});

test('retained YouTube sheets do not hide results, but visible sheets still block them',()=>{
  const sheet='<bottom-sheet-container role="dialog" aria-modal="true"></bottom-sheet-container>';
  for(const hidden of ['aria-hidden="true"','hidden','inert','style="display:none"']) {
    const html='<div '+hidden+'>'+sheet+'</div>'+card();
    assert.deepEqual(read(html),read(card()));
    assert.deepEqual(read(html+sheet),[]);
  }
});
