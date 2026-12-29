const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {bundledScript} = require('./bundled-script');
async function run({hide=false,show=false,afterWait=()=>{}}={}) {
  let now=0, clicks=0, waits=0;
  const location={pathname:'/watch',href:'https://m.youtube.com/watch?v=one&list=mix'};
  const state={hide,show};
  const document={querySelector(selector){
    if(selector.includes('Hide') && state.hide) return {click(){clicks++;state.hide=false;state.show=true;}};
    return selector.includes('Show') && state.show ? {} : null;
  }};
  const result=await vm.runInNewContext('(async()=>{'+bundledScript('YouTubePlaylistPanel')+'})()',{
    location,document,Date:{now:()=>now},setTimeout(resolve,ms){now+=ms;waits++;afterWait({location,state});resolve();}
  });
  return {result,clicks,waits};
}
test('expanded playlist is collapsed once using its own control',async()=>{
  assert.deepEqual(await run({hide:true}),{result:true,clicks:1,waits:0});
});
test('already collapsed playlist preserves user choice without polling',async()=>{
  assert.deepEqual(await run({show:true}),{result:false,clicks:0,waits:0});
});
test('late control on same page is used once',async()=>{
  assert.deepEqual(await run({afterWait:({state})=>state.hide=true}),{result:true,clicks:1,waits:1});
});
test('old request never collapses a new watch page or playlist',async()=>{
  for (const next of ['https://m.youtube.com/watch?v=two&list=mix','https://m.youtube.com/watch?v=one&list=other']) {
    assert.deepEqual(await run({afterWait:({location,state})=>{location.href=next;state.hide=true;}}),{result:false,clicks:0,waits:1});
  }
});
test('missing controls time out without clicking',async()=>{
  assert.deepEqual(await run(),{result:false,clicks:0,waits:16});
});
