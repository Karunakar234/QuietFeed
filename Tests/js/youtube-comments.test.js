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
