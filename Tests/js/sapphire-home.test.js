const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const app = path.resolve(__dirname, '../../QuietFeed');
const read = name => fs.readFileSync(path.join(app, name), 'utf8');
const home = read('Screens/HomeScreen.swift');
const theme = read('Theme/ObsidianGlass.swift');
const settings = read('Screens/SettingsScreens.swift');

test('Sapphire Home and Settings share independent defaults for previously hidden widgets', () => {
  for (const [key, value] of [['heroKey','true'], ['statusKey','true'], ['collapsedKey','false']]) {
    assert.ok(theme.includes('static let ' + key + ' = "sapphire.'));
    const line = home.split('\n').find(l => l.includes('@AppStorage(HomeAppearance.' + key + ')'));
    assert.ok(line?.endsWith(' = ' + value), key);
    assert.ok(settings.includes('HomeAppearance.' + key));
  }
});

test('Home places the hero above the launcher and keeps legacy lists behind All apps', () => {
  const body = home.slice(home.indexOf('ObsidianHomeHeader('),home.indexOf('// The floating dock'));
  assert.match(body,/if showHomeHero \{ sapphireHero \}\s+channelPicker\s+quickApps/);
  assert.match(body,/if showAllApps \{\s+if showHomeFavorites \{ favoritesRow \}\s+allPlatformsSection\s+\} else if showHomeContinueWatching && !channelHistory.isEmpty \{\s+continueWatchingSection\s+\} else if !channelApps.isEmpty \{\s+discoveryShelf/);
  assert.equal(body.match(/allPlatformsSection/g)?.length,1);
  assert.equal(body.match(/favoritesRow/g)?.length,1);
});

test('all three Sapphire images resolve to real JPEGs in the asset catalog', () => {
  for (const name of ['SapphireHero','SapphireRail','SapphireOrbitArt']) {
    assert.ok(home.includes('"' + name + '"'));
    const base = 'Assets.xcassets/' + name + '.imageset/';
    const {images} = JSON.parse(read(base + 'Contents.json'));
    const file = images.find(img => img.idiom === 'universal').filename;
    const bytes = fs.readFileSync(path.join(app, base, file));
    assert.equal(bytes.readUInt16BE(0),0xffd8);
    assert.equal(bytes.readUInt16BE(bytes.length - 2),0xffd9);
  }
});

test('Sapphire previews have real geometry and valid mesh references', () => {
  const folder = 'Assets.xcassets/SapphireWhale.dataset/';
  const meta = JSON.parse(read(folder+'Contents.json'));
  const parts = JSON.parse(read(folder+meta.data[0].filename));
  for (const name of ['flipper','fluke','eye']) assert.equal(parts.filter(p=>p.name===name).length,2);
  for (const part of parts) {
    assert.equal(part.vertices.length % 3,0);
    assert.equal(part.indices.length % 3,0);
    assert.equal(part.normals.length,part.vertices.length);
    assert.ok(part.vertices.every(Number.isFinite) && part.normals.every(Number.isFinite));
    assert.ok(part.indices.every(i=>Number.isInteger(i) && i>=0 && i<part.vertices.length/3));
    const depth = part.vertices.filter((_,i)=>i%3===2);
    assert.ok(Math.max(...depth) > Math.min(...depth));
  }
});

test('iPhone exposes separate 3D preview actions without a second provider player', () => {
  const stage = read('Screens/SapphirePreview.swift');
  assert.equal(home.match(/SapphirePreviewButton\(preview:/g)?.length,3);
  assert.match(home,/sheet\(item: \$preview3D\)/);
  assert.match(stage,/SCNGeometryElement\(indices: part.indices/);
  assert.match(stage,/SCNBox\(/);
  assert.match(stage,/DragGesture/);
  assert.match(stage,/!reduceMotion && !voiceOver && !reducedEffects/);
  assert.match(stage,/view.scene = nil/);
  assert.doesNotMatch(stage,/WKWebView|AVPlayer|PlayerSession/);
});

test('Home renders the live Sapphire scene with a static fallback and pauses when hidden', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  assert.match(home,/SapphireHeroScene\(active: session.platform == nil, pulse: heroPulse\)/);
  assert.match(home,/#else\s+Image\("SapphireHero"\)/);
  assert.match(home,/heroPulse \+= 1/);
  // Real geometry and depth-aware layers, not a flat image.
  for (const part of ['NSDataAsset(name: "SapphireWhale")','waterDisc(','SCNTube(','SCNTorus(','SCNParticleSystem()','SCNBillboardConstraint()','makeIsland(']) {
    assert.ok(scene.includes(part), part);
  }
  assert.match(scene,/writesToDepthBuffer = false   \/\/ reads depth/);
  // Quality and lifecycle: still artwork for reduced effects, single frame for Reduce Motion, paused offscreen.
  assert.match(scene,/if reducedEffects \|\| thermal == \.critical \{ return \.still \}/);
  assert.match(scene,/if reduceMotion \|\| lowPower \|\| thermal == \.serious \{ return \.frozen \}/);
  assert.match(scene,/running: active && visible && phase == \.active/);
  assert.match(scene,/onScrollVisibilityChange/);
  assert.match(scene,/view\.isPlaying = animate/);
  assert.match(scene,/motion\.stopDeviceMotionUpdates\(\)/);
  assert.match(scene,/\.accessibilityHidden\(true\)/);
  assert.doesNotMatch(scene,/WKWebView|AVPlayer|PlayerSession|requestAuthorization/);
});

test('Music dock shows a procedural holographic waveform without dropping controls', () => {
  const platform = read('Screens/PlatformScreen.swift');
  const wave = read('Theme/HolographicWaveform.swift');
  const dock = platform.slice(platform.indexOf('private struct MusicDock'), platform.indexOf('private struct QuietFeedVideoRoutePicker'));
  assert.match(dock,/HolographicWaveform\(playing: state.playing\)/);
  for (const label of ['"Previous track"','"Next track"','Close music player','Expand \\(state.title)']) assert.ok(dock.includes(label), label);
  assert.match(dock,/showsWaveform: Bool \{ !window.compact && !window.stacked \}/);
  // Honest labelling: the motif is not audio analysis, is hidden from VoiceOver and rests when paused.
  assert.match(wave,/not audio analysis/);
  assert.match(wave,/\.accessibilityHidden\(true\)/);
  assert.match(wave,/paused: reduceMotion \|\| \(settled && !playing\)/);
});

test('Home uses crystal tiles and open-book spatial cards with accessible fallbacks', () => {
  const dim = read('Theme/SapphireDimensional.swift');
  assert.match(home,/\.crystalTile\(tint: PlatformAccentProvider.color\(for: app.id\)\)/);
  assert.match(home,/\.buttonStyle\(CrystalPressStyle\(\)\)/);
  assert.match(home,/\.spatialCard\(SpatialCardSide\(index: index\)/);
  assert.equal(home.match(/\.spatialCard\(/g)?.length, 2);
  assert.match(dim,/let plain = reducedEffects \|\| reduceTransparency/);
  assert.match(dim,/guard !reduceMotion, !plain else \{ return \}/);
  assert.doesNotMatch(dim,/glassEffect|\.blur\(radius: [0-9]+\)\s*\n\s*\.background\(\.ultraThinMaterial/);
});
