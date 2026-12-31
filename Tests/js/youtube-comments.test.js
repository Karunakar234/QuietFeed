const test = require('node:test');
const assert = require('node:assert/strict');
const {JSDOM} = require('jsdom');
const {bundledScript} = require('./bundled-script');
const source = bundledScript('YouTubeComments');
const id = 'a1234567890';
const page = 'https://m.youtube.com/watch?v=' + id;
function read(html, reveal=false, url=page) {
  const {window:w} = new JSDOM(html,{url,runScripts:'outside-only'});
  try {
    const actions=[];
    w.HTMLElement.prototype.getClientRects=()=>[{}];
    w.HTMLElement.prototype.scrollIntoView=function(){actions.push('scroll '+this.localName);};
    w.document.addEventListener('click', e=>{e.preventDefault();actions.push('click '+e.target.localName);},true);
    const before=w.document.body.innerHTML;
    const result=w.eval('(function(videoID,reveal){'+source+'})')(id,reveal);
    assert.equal(w.document.body.innerHTML,before);
    if(!reveal) assert.deepEqual(actions,[]);
    return reveal ? {result,actions} : result===null ? null : JSON.parse(result);
  } finally {w.close();}
}
const row=(text,link='/@example?si=private')=>'<ytm-comment-renderer><a class="comment-author-text" href="'+link+'">Creator</a><div class="comment-text">'+text+'</div></ytm-comment-renderer>';
test('comments extract visible timestamp text, deduplicate and strip author tracking',()=>{
  const html=row('Start 0:00, <a href="https://bad.example/">2:03</a> 2:03 and 1:02:03');
  assert.deepEqual(read(html+html),[{author:'Creator',path:'@example',text:'Start 0:00, 2:03 2:03 and 1:02:03',times:[0,123,3723]}]);
  assert.deepEqual(read(row('1:99 1:88:22 01:2 1234:01'))[0].times,[]);
});
test('comments ignore editors, hidden content and forms',()=>{
  const hidden=row('secret');
  const html='<form>'+hidden+'</form><div hidden>'+hidden+'</div><div style="opacity:0">'+hidden+'</div>'+
    row('<div contenteditable="true">draft</div>')+row('hello<span aria-hidden="true">secret</span>');
  assert.deepEqual(read(html).map(r=>r.text),['hello']);
});
test('comment authors only link to unambiguous YouTube channels',()=>{
  for(const href of ['https://youtube.com.example.org/@bad','/@bad/checkout','/account','https://guest@youtube.com/@unsafe']) {
    assert.equal(read(row('message',href))[0].path,'');
  }
  assert.equal(read(row('message','/@సంగీతం'))[0].path,'@సంగీతం');
});
test('comments reject stale videos and restricted pages',()=>{
  for(const url of [page+'&v=other',page.replace(id,'b1234567890'),page.replace('watch','signin'),page.replace('m.youtube','music.youtube')]) {
    assert.equal(read(row('message'),false,url),null);
  }
  assert.equal(read('<input type=password>'+row('message')),null);
});
test('comment list, body and timestamp counts are bounded',()=>{
  const html=Array.from({length:55},(_,i)=>row(i+' 0:01 0:02 0:03 0:04 0:05 0:06 0:07 0:08 0:09 '+'a'.repeat(1500))).join('');
  const rows=read(html);
  assert.equal(rows.length,50);
  assert.equal(rows[0].text.length,1200);
  assert.equal(rows[0].times.length,8);
});
test('explicit reveal scrolls to a loaded comment without clicking a reply',()=>{
  const result=read(row('hello<button>Reply</button>'),true);
  assert.deepEqual(result,{result:true,actions:['scroll ytm-comment-renderer']});
});
test('only a unique comments entry point receives a reveal tap',()=>{
  const entry='<ytm-comments-entry-point-header-renderer>Comments</ytm-comments-entry-point-header-renderer>';
  assert.deepEqual(read(entry,true).actions,['scroll ytm-comments-entry-point-header-renderer','click ytm-comments-entry-point-header-renderer']);
  for(const html of [entry+entry,'<form>'+entry+'</form>','<dialog open></dialog>'+entry,'<button>Post</button>']) {
    assert.deepEqual(read(html,true),{result:false,actions:[]});
  }
});
test('the carousel comments entry point is tapped by structure, and hidden sheets do not block it',()=>{
  const carousel='<yt-video-metadata-carousel-view-model role="button" aria-label="Comments"><h2>Comments</h2>'+
    '<yt-comment-teaser-carousel-item-view-model><comments-entry-point-teaser-view-model>Preview</comments-entry-point-teaser-view-model>'+
    '</yt-comment-teaser-carousel-item-view-model></yt-video-metadata-carousel-view-model>';
  const sheet='<bottom-sheet-container role="dialog" aria-modal="true" aria-hidden="true"></bottom-sheet-container>';
  assert.deepEqual(read(sheet+sheet+carousel,true).actions,
    ['scroll yt-video-metadata-carousel-view-model','click yt-video-metadata-carousel-view-model']);
  // Another carousel (chapters, for example) without the comments teaser is never tapped.
  const other='<yt-video-metadata-carousel-view-model role="button"><h2>Chapters</h2></yt-video-metadata-carousel-view-model>';
  assert.deepEqual(read(other,true),{result:false,actions:[]});
  for(const html of [carousel+carousel,'<a href="/x">'+carousel+'</a>','<div aria-modal="true"></div>'+carousel,
    carousel.replace('Preview','<textarea></textarea>')]) {
    assert.deepEqual(read(html,true),{result:false,actions:[]});
  }
});
test('the 2026 mobile comment renderer is read although it hides its own text from VoiceOver',()=>{
  const modern=(text,hidden='')=>'<ytm-comment-thread-renderer'+hidden+'><ytm-comment-renderer>'+
    '<a class="YtmCommentRendererIconContainer" href="/@maker?si=private"><img></a>'+
    '<button class="YtmCommentRendererContent"><div class="YtmCommentRendererHeader">'+
    '<span class="YtmCommentRendererTitle" aria-hidden="true"><span role="text">@maker</span></span>'+
    '<span class="YtmCommentRendererPublishedTime">2 days ago</span></div>'+
    '<p class="YtmCommentRendererText" aria-hidden="true"><span role="text">'+text+'</span></p></button>'+
    '</ytm-comment-renderer></ytm-comment-thread-renderer>';
  assert.deepEqual(read(modern('Great at 4:05')),[{author:'@maker',path:'@maker',text:'Great at 4:05',times:[245]}]);
  // Anything else still hides it: a hidden thread, or hidden spans inside the text.
  assert.deepEqual(read(modern('secret',' aria-hidden="true"')),[]);
  assert.deepEqual(read(modern('shown<span aria-hidden="true"> secret</span>')).map(r=>r.text),['shown']);
});

test('a preview or placeholder cannot masquerade as the open thread',()=>{
  const carousel='<yt-video-metadata-carousel-view-model role="button">'+
    '<comments-entry-point-teaser-view-model>'+row('Preview')+'</comments-entry-point-teaser-view-model>'+
    '</yt-video-metadata-carousel-view-model>';
  const html='<ytm-comment-renderer></ytm-comment-renderer>'+carousel;
  assert.deepEqual(read(html),[]);
  assert.deepEqual(read(html,true).actions,
    ['scroll yt-video-metadata-carousel-view-model','click yt-video-metadata-carousel-view-model']);
  assert.deepEqual(read(html+row('Loaded')).map(r=>r.text),['Loaded']);
  assert.deepEqual(read(html+row('Loaded'),true).actions,['scroll ytm-comment-renderer']);
});

test('one explicit reveal followed by read-only polls handles a delayed thread and changed video',()=>{
  const {window:w}=new JSDOM('<ytm-comments-entry-point-header-renderer>Comments</ytm-comments-entry-point-header-renderer>',
    {url:page,runScripts:'outside-only'});
  try {
    w.HTMLElement.prototype.getClientRects=()=>[{}];
    w.HTMLElement.prototype.scrollIntoView=()=>{};
    let taps=0;
    w.document.addEventListener('click',()=>taps++);
    const run=w.eval('(function(videoID,reveal){'+source+'})');
    assert.equal(run(id,true),true);
    assert.equal(run(id,false),'[]');
    w.document.body.insertAdjacentHTML('beforeend',row('At 1:20'));
    assert.deepEqual(JSON.parse(run(id,false))[0].times,[80]);
    w.history.replaceState(null,'','/watch?v=b1234567890');
    assert.equal(run(id,false),null);
    assert.equal(taps,1);
  } finally {w.close();}
});

test('disabled comment controls are reported without scrolling or tapping and recover on refresh',()=>{
  const header='<ytm-comments-entry-point-header-renderer disabled>Comments</ytm-comments-entry-point-header-renderer>';
  const carousel='<yt-video-metadata-carousel-view-model role="button"><comments-entry-point-teaser-view-model></comments-entry-point-teaser-view-model></yt-video-metadata-carousel-view-model>';
  for (const html of [header, '<div aria-disabled="true">'+carousel+'</div>',carousel.replace('role=', 'aria-disabled="true" role=')]) {
    assert.deepEqual(read(html,true),{result:false,actions:[]});
    assert.deepEqual(read(html),{disabled:true});
    assert.equal(read(html+row('Already open'))[0].text,'Already open');
  }
  assert.deepEqual(read('<div hidden>'+header+'</div>'),[]);
  assert.deepEqual(read(header+carousel),[]);
  assert.deepEqual(read(carousel),[]);
  assert.equal(read(carousel,true).result,true);
});

test('never click a busy entry or a target invalidated during scrolling',()=>{
  const html='<ytm-comments-entry-point-header-renderer>Comments</ytm-comments-entry-point-header-renderer>';
  assert.deepEqual(read('<div aria-busy="true">'+html+'</div>',true),{result:false,actions:[]});
  for (const change of ['navigate','disable','replace','dialog']) {
    const {window:w}=new JSDOM(html,{url:page,runScripts:'outside-only'});
    try {
      const entry=w.document.body.firstElementChild;
      let taps=0;
      entry.addEventListener('click',()=>taps++);
      w.HTMLElement.prototype.getClientRects=()=>[{}];
      entry.scrollIntoView=()=>{
        if(change==='navigate') w.history.replaceState(null,'','/watch?v=b1234567890');
        if(change==='disable') entry.setAttribute('aria-disabled','true');
        if(change==='replace') entry.replaceWith(entry.cloneNode(true));
        if(change==='dialog') w.document.body.insertAdjacentHTML('beforeend','<dialog open></dialog>');
      };
      const run=w.eval('(function(videoID,reveal){'+source+'})');
      assert.equal(run(id,true),false,change);
      assert.equal(taps,0);
    } finally {w.close();}
  }
});

test('refresh detects comments becoming available on the same watch page without tapping',()=>{
  const {window:w}=new JSDOM('<ytm-comments-entry-point-header-view-model aria-disabled="true"></ytm-comments-entry-point-header-view-model>',
    {url:page,runScripts:'outside-only'});
  try {
    w.HTMLElement.prototype.getClientRects=()=>[{}];
    let taps=0;
    w.document.addEventListener('click',()=>taps++);
    const run=w.eval('(function(videoID,reveal){'+source+'})');
    assert.deepEqual(JSON.parse(run(id,false)),{disabled:true});
    w.document.body.firstElementChild.removeAttribute('aria-disabled');
    assert.deepEqual(JSON.parse(run(id,false)),[]);
    w.document.body.insertAdjacentHTML('beforeend',row('Available'));
    assert.equal(JSON.parse(run(id,false))[0].text,'Available');
    assert.equal(taps,0);
  } finally {w.close();}
});
