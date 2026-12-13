// Build-free inventory checks. The Swift MediaIdentityTests exercise the actual validator.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const read = name => fs.readFileSync(path.resolve(__dirname,'../..',name),'utf8');
const platforms = JSON.parse(read('QuietFeed/Filtering/rules.json')).platforms;
const source = read('QuietFeedShared/WatchLaterHandoff.swift');
const owners = [...source.matchAll(/SharedWatchLaterProvider\(id: "([^"]+)", name: "[^"]+", allowedHosts: (\[[^\]]+\])\)/g)]
    .map(([,id,hosts])=>({id,hosts:JSON.parse(hosts)}));
test('shared media registry has one row per app and no ambiguous content domains',()=>{
    assert.deepEqual(owners.map(p=>p.id).sort(),platforms.map(p=>p.id).sort());
    const hosts=owners.flatMap(p=>p.hosts);
    assert.equal(new Set(hosts).size,hosts.length);
    assert.ok(!hosts.includes('accounts.google.com'));
    assert.ok(!hosts.includes('accounts.spotify.com'));
});
test('app and extension use the same content registry',()=>{
    for(const file of ['QuietFeed/Models/WatchLater.swift','QuietFeedShare/QuietFeedShare.swift']){
        assert.match(read(file),/SharedWatchLaterValidator\.defaultProviders/);
    }
});
test('each registered launch host belongs to the expected provider and has an explicit ID rule',()=>{
    const cases=[...source.matchAll(/^        case (.+?):/gm)].flatMap(m=>JSON.parse('['+m[1]+']'));
    for(const platform of platforms){
        const host=new URL(platform.base_url).hostname;
        const matches=owners.flatMap(p=>p.hosts.filter(h=>host===h||host.endsWith('.'+h))
            .map(h=>({id:p.id,domain:h}))).sort((a,b)=>b.domain.length-a.domain.length);
        assert.equal(matches[0]?.id,platform.id,host);
        assert.ok(cases.includes(platform.id),platform.id);
    }
});
