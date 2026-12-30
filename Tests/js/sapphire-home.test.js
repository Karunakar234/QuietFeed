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
  assert.match(body,/if showHomeHero \{ sapphireHero\.frame[\s\S]*?if viewport.mode == \.stacked \{ channelPicker \}\s+quickApps/);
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
  assert.equal(home.match(/SapphirePreviewButton\(preview:/g)?.length,2);
  assert.match(home,/preview3D = SapphirePreview\(title: item\?\.title/);
  assert.match(home,/sheet\(item: \$preview3D\)/);
  assert.match(stage,/SapphireHeroBuilder\.makeWhale\(\)/);
  assert.match(read('Screens/SapphireHeroScene.swift'), /SCNGeometryElement\(indices: part.indices/);
  assert.doesNotMatch(stage,/fillMode = \.lines/);
  assert.match(stage,/SCNBox\(/);
  assert.match(stage,/DragGesture/);
  assert.match(stage,/SapphireHeroQuality\.current\(reducedEffects: reducedEffects, reduceMotion: reduceMotion,/);
  assert.match(stage,/var offersMotion: Bool \{ quality\.animates && !voiceOver \}/);
  assert.match(stage,/var spins: Bool \{ presented && offersMotion && !paused \}/);
  assert.match(stage,/let spin = activity\.spins[\s\S]*?view\.isPlaying = spin/);
  assert.match(stage,/view.scene = nil/);
  assert.doesNotMatch(stage,/WKWebView|AVPlayer|PlayerSession/);
});

test('Home defaults to live geometry and pauses the scene when hidden', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  assert.match(home,/SapphireHeroScene\(active: session.platform == nil && preview3D == nil, pulse: heroPulse,\s+kind: heroKind, thumbnail: channel == \.watch \? item\?\.thumbnailURL : nil\)/);
  assert.match(home,/private var liveWhale = true/);
  assert.match(home,/if liveWhale \{[\s\S]*?\} else \{\s+SapphireStillHero\(kind: heroKind\)/);
  assert.match(home,/Image\("SapphireHero"\)\.resizable\(\)\.scaledToFit\(\)/);
  assert.match(home,/Toggle\("Live 3D scenes", isOn: \$liveWhale\)/);
  assert.match(home,/heroPulse \+= 1/);
  // Real geometry and depth-aware layers, not a flat image.
  for (const part of ['NSDataAsset(name: "SapphireWhale")','waterDisc(','SCNTube(','SCNTorus(','SCNParticleSystem()','SCNBillboardConstraint()','makeIsland(']) {
    assert.ok(scene.includes(part), part);
  }
  assert.match(scene,/writesToDepthBuffer = false   \/\/ reads depth/);
  // Quality and lifecycle: still artwork for reduced effects, single frame for Reduce Motion, paused offscreen.
  assert.match(scene,/if reducedEffects \|\| thermal == \.critical \{ return \.still \}/);
  assert.match(scene,/if reduceMotion \|\| lowPower \|\| thermal == \.serious \{ return \.frozen \}/);
  assert.match(scene,/var isPresented: Bool \{ active && visible && isActiveTab && phase == \.active \}/);
  assert.match(scene,/SapphireHeroStage\(quality: quality, running: isPresented,/);
  assert.match(scene,/let animate = running && quality\.animates/);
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
  assert.match(wave,/paused: frozen \|\| \(settled && !playing\)/);
  assert.match(wave,/let frozen = reduceMotion \|\| plain \|\| scenePhase != \.active/);
  assert.match(wave,/let plain = reducedEffects \|\| reduceTransparency/);
  assert.match(wave,/SapphireRibbon\.sample\(/);
  assert.match(wave,/\.allowsHitTesting\(false\)/);
  assert.match(wave,/phaseOrigin = phase\(at: now, running: old\)/);
});

test('Home uses crystal tiles and open-book spatial cards with accessible fallbacks', () => {
  const dim = read('Theme/SapphireDimensional.swift');
  assert.match(home,/\.crystalTile\(tint: PlatformAccentProvider.color\(for: app.id\)\)/);
  assert.match(home,/\.buttonStyle\(CrystalPressStyle\(\)\)/);
  assert.match(home,/\.spatialCard\(SpatialCardSide\(index: index\)/);
  assert.equal(home.match(/\.spatialCard\(/g)?.length, 2);
  assert.match(dim,/let plain = reducedEffects \|\| reduceTransparency/);
  assert.match(dim,/guard !reduceMotion, !plain else \{ return \}/);
  // Tiles and cards repeat in scrolling rows, so they stay drawn rather than live glass.
  const repeated = dim.slice(dim.indexOf('struct CrystalTile'), dim.indexOf('struct CrystalCircle'));
  assert.doesNotMatch(repeated,/glassEffect|ultraThinMaterial/);
});

test('Provider headers use crystal circles and a wordmark without dropping controls', () => {
  const prims = read('Theme/Primitives.swift');
  const caps = read('Web/PlatformCapabilities.swift');
  const platform = read('Screens/PlatformScreen.swift');
  const bar = prims.slice(prims.indexOf('struct WebTopBar'), prims.indexOf('private var accountButton', prims.indexOf('private func crystalHeaderButton')));
  assert.equal(bar.match(/^\s+crystalHeaderButton\("/gm)?.length, 3);
  assert.match(bar,/\.crystalCircle\(enabled: !graphite\)\s+\.frame\(minWidth: Layout.minTap, minHeight: Layout.minTap\)/);
  // Order: provider controls, Search, provider profile, Close.
  const order = ['ProviderHeaderButtons(buttons:', 'crystalHeaderButton("Search', 'account on the page"', 'crystalHeaderButton("Close'].map(s => bar.indexOf(s));
  assert.ok(order.every((v, i) => v > 0 && (i === 0 || v > order[i - 1])), order.join(','));
  assert.match(caps,/var treatment: Treatment = \.integrated/);
  assert.match(caps,/var showsLocalAvatar = false/);
  assert.match(platform,/integrated: style.treatment == \.integrated/);
  assert.match(prims,/graphite \|\| !integrated/);
  // The wordmark is the provider name only; no account label sneaks in.
  const mark = bar.slice(bar.indexOf('} else if showsWordmark {'), bar.indexOf('.padding(.horizontal, Space.s4)', bar.indexOf('} else if showsWordmark {')));
  assert.match(mark,/Text\(title\)/);
  assert.doesNotMatch(mark,/accountLabel/);
});

test('Provider docks use shared dimensions and retain accessible selection', () => {
  const platform = read('Screens/PlatformScreen.swift');
  const bar = read('Theme/UnifiedFooter.swift');
  assert.match(platform,/UnifiedFooter\(items: platformTabs\)/);
  assert.match(bar,/ForEach\(items\)/);
  assert.match(bar,/UnifiedFooterMetrics.height\(showsLabels: showsLabels\)/);
  assert.match(read('Theme/UnifiedFooterStyle.swift'),/content\.sapphireDock\(cornerRadius: radius\)/);
  assert.match(bar,/accessibilityLabel\(item\.localizedTitle == nil \? Text\(item\.accessibilityTitle\) : item\.labelText\)/);
  assert.match(bar,/accessibilityAddTraits\(item\.isActive \? \.isSelected : \[\]\)/);
});

test('Blocking shows a Sapphire shield hero driven by the real Focus state and charts recorded usage only', () => {
  const control = read('Screens/ControlCenterScreens.swift');
  const dim = read('Theme/SapphireDimensional.swift');
  assert.match(control,/SapphireShieldHero\(progress: focus\.isActive \? 1 : \(focus\.isEnabled \? 0\.35 : 0\), active: focus\.isActive\)/);
  assert.equal(control.match(/labelStyle\(SapphireCheckLabelStyle\(\)\)/g)?.length, 2);
  const hero = dim.slice(dim.indexOf('struct SapphireShieldHero'), dim.indexOf('struct SapphireCheckLabelStyle'));
  assert.match(hero,/private var animates: Bool \{ active && !reduceMotion && !reducedEffects \}/);
  assert.match(hero,/paused: !animates/);
  assert.match(hero,/\.accessibilityHidden\(true\)/);
  // The daily chart reads recorded rows and gives each bar an accessible date and duration.
  const chart = control.slice(control.indexOf('Chart(dailyRows)'), control.indexOf('GlassSectionCard("Platform breakdown"'));
  assert.match(chart,/\.foregroundStyle\(SapphireChart\.barFill\)/);
  assert.match(chart,/\.accessibilityLabel\(row\.date\.formatted/);
  assert.match(chart,/\.accessibilityValue\(Duration\.seconds\(row\.duration\)/);
});

test('Search and Library use Sapphire glass rows, crystal artwork edges and glass empty states', () => {
  const search = read('Screens/SearchResults.swift');
  const library = read('Screens/UniversalLibraryScreen.swift');
  const glass = read('Theme/ObsidianGlass.swift');
  const section = search.slice(search.indexOf('private struct SearchResultSection'), search.indexOf('private struct SearchResultButton'));
  assert.match(section,/\.obsidianGlassSurface\(cornerRadius: Radius\.lg\)/);
  // Only real, allow-listed thumbnails get the crystal edge; rows are not tilted.
  assert.match(search,/SearchThumbnail\(url: url, platformID: artworkPlatformID\)\s+\.frame\(width: 56, height: 40\)\s+\.crystalEdge\(cornerRadius: 8\)/);
  assert.doesNotMatch(search,/spatialCard/);
  assert.match(search,/GlassEmptyState\(\s+symbol: "magnifyingglass",\s+title: "No Local Results"/);
  assert.match(library,/\.spatialCard\(SpatialCardSide\(index: index\), tint: PlatformAccentProvider\.color\(for: item\.platformID\)/);
  assert.match(library,/CrystalSymbol\(symbol: symbol\)/);
  assert.equal(library.match(/\.listRowBackground\(Color\.clear\)/g)?.length, 2);
  assert.match(glass,/struct GlassEmptyState[\s\S]*?CrystalSymbol\(symbol: symbol, size: 52\)/);
  // Preview sample titles stay debug-only.
  assert.ok(library.lastIndexOf('#if DEBUG') < library.indexOf('Preview sample one'));
});

test('All Platforms and Edit Home use crystal tiles, glass groups and Sapphire controls', () => {
  const cards = read('Screens/HomeCards.swift');
  const edit = read('Screens/EditHomeScreen.swift');
  const tile = cards.slice(cards.indexOf('struct PlatformAppTile'), cards.indexOf('struct FavoriteBrandCard'));
  assert.match(tile,/\.crystalTile\(tint: PlatformAccentProvider\.color\(for: platform\.id\)\)/);
  assert.match(tile,/\.buttonStyle\(CrystalPressStyle\(\)\)/);
  // Favourite actions and VoiceOver stay on the tile.
  assert.match(tile,/accessibilityAction\(named: isFavorite \? "Remove from Favorites" : "Add to Favorites", toggleFavorite\)/);
  const grid = home.slice(home.indexOf('private var platformGrid'), home.indexOf('private var recentRow'));
  assert.match(grid,/\.obsidianGlassSurface\(cornerRadius: Radius\.lg\)/);
  assert.equal(edit.match(/ThemedSection\(/g)?.length, 4);
  assert.match(edit,/\.scrollContentBackground\(\.hidden\)\s+\.background \{ ObsidianGlassBackground\(\) \}/);
  assert.match(edit,/\.onMove \{ source, destination in/);
  assert.match(edit,/draft\.apply\(to: settings\)/);
});

test('Onboarding and the tab switcher use Sapphire crystal tiles and glass cards without changing behaviour', () => {
  const onboarding = read('Screens/OnboardingFlow.swift');
  const tabs = read('Screens/BrowserTabsScreen.swift');
  const primitives = read('Theme/Primitives.swift');
  assert.match(onboarding,/Image\("SapphireHero"\)[\s\S]{0,500}?\.accessibilityHidden\(true\)/);
  assert.match(onboarding,/platformID: platform\.id, isSelected: setting\?\.isEnabled \?\? false\) \{\s+setting\?\.isEnabled\.toggle\(\)/);
  assert.match(onboarding,/\.disabled\(!anySelected\)/);
  const tile = primitives.slice(primitives.indexOf('struct PlatformTile'), primitives.indexOf('struct ToggleRow'));
  assert.match(tile,/if let platformID \{\s+PlatformBrandIcon\(platformID: platformID, size: 30\)/);
  assert.match(tile,/accessibilityAddTraits\(isSelected \? \[\.isButton, \.isSelected\] : \.isButton\)/);
  const sheet = tabs.slice(tabs.indexOf('private struct BrowserTabListSheet'), tabs.indexOf('struct LoginMethodSheet'));
  assert.match(sheet,/\.obsidianGlassSurface\(cornerRadius: Radius\.md, isSelected: isActive\)/);
  assert.match(sheet,/\.accessibilityAddTraits\(isActive \? \.isSelected : \[\]\)/);
  assert.match(sheet,/swipeActions \{\s+Button\("Close", role: \.destructive\) \{ model\.closeTab\(tab\.id\) \}/);
  // No page snapshots exist, so the switcher must not show invented previews.
  assert.doesNotMatch(sheet,/AsyncImage|takeSnapshot|crystalEdge/);
});

test('Home sheets, Facebook More and Automation use crystal symbols and glass without changing actions', () => {
  const cards = read('Screens/HomeCards.swift');
  const more = read('Screens/FacebookMoreSheet.swift');
  const automation = read('Screens/AutomationCenterScreen.swift');
  const focusSheet = home.slice(home.indexOf('struct FocusQuickStartSheet'), home.indexOf('#Preview("Home: platforms by category")'));
  assert.match(focusSheet,/SapphireShieldHero\(progress: focus\.isActive \? 1 : \(focus\.isEnabled \? 0\.35 : 0\), active: focus\.isActive\)/);
  assert.match(focusSheet,/await focus\.start\(minutes: 25\)/);
  const notes = cards.slice(cards.indexOf('struct HomeNotificationsSheet'), cards.indexOf('struct HomeProfileSheet'));
  assert.match(notes,/GlassEmptyState\(symbol: "bell\.slash"/);
  assert.match(notes,/open\(entry\)\s+dismiss\(\)/);
  const profile = cards.slice(cards.indexOf('struct HomeProfileSheet'), cards.indexOf('enum HomeFavoriteOrder'));
  assert.equal(profile.match(/ThemedSection\(/g)?.length, 2);
  assert.match(profile,/CrystalSymbol\(symbol: symbol, size: 30\)/);
  assert.match(more,/\.obsidianGlassSurface\(cornerRadius: 20, isSelected: selected\)/);
  assert.match(more,/\.accessibilityAddTraits\(selected \? \.isSelected : \[\]\)/);
  assert.match(more,/dismiss\(\)\s+onOpen\(id\)/);
  assert.match(automation,/CrystalSymbol\(symbol: symbol, tint: tint, size: 36\)/);
  assert.doesNotMatch(automation,/\.orange/);
});

test('All six destinations stay reachable without a system More tab on iOS', () => {
  const root = read('App/RootView.swift');
  const ios = root.slice(root.indexOf('private var pages:'),root.indexOf('#else',root.indexOf('private var pages:')));
  assert.match(ios,/ForEach\(AppTab.allCases/);
  assert.match(ios,/visited.contains\(tab\)/);
  assert.doesNotMatch(ios,/TabView\(/);
  assert.match(root,/case \.library: NavigationStack \{ SavedLibraryScreen\(\)/);
  const library = read('Screens/UniversalLibraryScreen.swift');
  assert.match(library,/ToolbarItem\(placement: \.topBarLeading\) \{\s+Button\("Done"\) \{ dismiss\(\) \}/);
  assert.match(home,/case \.library, \.librarySearch:\s+searchCollection = nil\s+showSavedLibrary = true/);
});

test('Accessibility sizes reflow Sapphire grids, rows and chart axes, and the still hero never widens Home', () => {
  const library = read('Screens/UniversalLibraryScreen.swift');
  const filters = read('Screens/FiltersScreen.swift');
  const stats = read('Screens/ControlCenterScreens.swift');
  for (const source of [library, stats]) {
    assert.match(source,/dynamicTypeSize\.isAccessibilitySize \? 300 : 145/);
  }
  assert.match(library,/ViewThatFits/);
  assert.match(filters,/struct FilterPlatformCard[\s\S]{0,2000}?@Environment\(\\\.dynamicTypeSize\)/);
  assert.match(stats,/AxisMarks\(values: \.automatic\(desiredCount: [^)]*isAccessibilitySize \? 3 : 6/);
  // The Reduce Visual Effects still artwork overlays a flexible view instead of reporting its fill size.
  const scene = read('Screens/SapphireHeroScene.swift');
  assert.match(scene,/if quality == \.still \{\s+SapphireStillHero\(kind: kind\)/);
  const still = scene.slice(scene.indexOf('struct SapphireStillHero:'),scene.indexOf('extension SapphireHeroBuilder'));
  assert.match(still,/Color\.clear\.overlay \{[\s\S]*Image\("SapphireHero"\)\.resizable\(\)\.scaledToFill\(\)[\s\S]*\}\.clipped\(\)\.accessibilityHidden\(true\)/);
  assert.doesNotMatch(still,/SCNView|AsyncImage/);
});

test('Sapphire keeps the wordmark inline and channels horizontal on narrow screens', () => {
  const header = theme.slice(theme.indexOf('struct ObsidianHomeHeader'), theme.indexOf('struct ObsidianSectionHeader'));
  assert.match(header, /Image\("BrandMark"\)[\s\S]*title\.layoutPriority/);
  assert.doesNotMatch(header, /titleOnOwnRow/);
  const picker = home.slice(home.indexOf('private var channelPicker'), home.indexOf('private var statusStrip'));
  assert.match(picker, /ViewThatFits[\s\S]*ScrollView\(\.horizontal\)/);
  assert.doesNotMatch(picker, /VStackLayout/);
});

test('Listen and music previews share crystal headphone geometry', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  assert.match(home, /case \.listen: \.headphones/);
  assert.match(home, /headphones: channel == \.listen, heroKind: heroKind/);
  assert.match(scene, /case \.headphones:\s+model = makeHeadphones\(\)/);
  assert.match(home, /headphones: Channel.listen.includes\(item.platformID\)/);
  assert.match(scene, /SCNShape\(path: path/);
  assert.match(scene, /let pad = piece\(SCNTorus/);
  assert.match(read('Screens/SapphirePreview.swift'), /SapphireHeroBuilder.makeHeadphones\(\)/);
});

test('Resume selection is scoped to one item and honours existing routing checks', () => {
  const cards = read('Screens/HomeCards.swift');
  assert.match(cards, /accessibilityAdjustableAction/);
  assert.match(cards, /abs\(drag.translation.width\) > abs\(drag.translation.height\)/);
  assert.match(home, /pendingResume\?\.key == item.contentKey/);
  assert.match(home, /let total = item.totalDuration, total.isFinite, total > 1/);
  assert.match(home, /pendingResume == nil && rotateHighlights/);
  assert.match(home, /openHistory\(item, start: selectedTime\(item\)\)/);
  assert.match(home, /private func openHistory[\s\S]*?PlaybackHistoryItem.visible[\s\S]*?resumePosition: start \?\? item.position/);
});

test('WebKit restores explicit zero for on-demand media only and leaves missing times alone', () => {
  const model = read('Web/WebModel.swift');
  const start = model.indexOf('(function () {', model.indexOf('if restorePlaybackAfterLoad {'));
  const source = model.slice(start,model.indexOf('})();',start) + 5);
  for (const [startAt,duration,expected] of [[0,100,0], [0,Infinity,32], [-1,100,32], [48,100,48]]) {
    const media = {readyState: 1, currentTime: 32, duration, pause() {}};
    const script = source.replaceAll('\\(position)', String(startAt)).replaceAll('\\(shouldPlay)', 'false');
    new Function('document',script)({querySelector: () => media});
    assert.equal(media.currentTime,expected);
  }
});

test('Watch and preview routes use registered provider scenes with an alternate artwork mode', () => {
  const stage = read('Screens/SapphirePreview.swift');
  const providers = require('../../QuietFeed/Filtering/rules.json').platforms.map(p => p.id);
  const cases = [...stage.matchAll(/case "([a-z_]+)": self = \.(\w+)/g)];
  assert.equal(cases.length, 8);
  assert.equal(new Set(cases.map(m => m[2])).size, 8);
  for (const [,id,model] of cases) {
    assert.ok(providers.includes(id), id);
    assert.ok(stage.includes('case .' + model + ':'), model);
  }
  assert.match(home, /case \.watch: \.cinema/);
  assert.match(home, /case \.all: \.whale/);
  assert.match(home, /case \.social: \.conversation/);
  assert.match(stage, /heroKind: useModel \? preview.heroKind : nil/);
  assert.match(home, /exhibit: SapphireExhibit\(item.platformID\)/);
  assert.match(home, /contextMenu \{[\s\S]*?Button\("3D Preview"/);
  assert.match(stage, /sceneModel: useModel \? preview.exhibit : nil/);
  assert.match(stage, /view.scene\?\.isPaused = !spin/);
});

test('Provider lighting is shared and water spray is limited to the breaching whale', () => {
  const hero = read('Screens/SapphireHeroScene.swift');
  const preview = read('Screens/SapphirePreview.swift');
  assert.match(hero, /exhibit.illuminate\(scene\)/);
  assert.match(preview, /sceneModel.illuminate\(scene\)/);
  assert.match(preview, /scene.lightingEnvironment.contents = SapphireHeroArt\.panorama\(sky\)/);
  assert.match(hero, /let breach = exhibit == nil && !headphones/);
  assert.match(hero, /if breach \{[\s\S]*?splash.birthRate/);
  assert.match(hero, /guard showBubbles else/);
  assert.match(preview, /\.id\(resetRevision\)/);
  assert.doesNotMatch(preview, /removeAction\(forKey: "float"\)/);
});

test('Sapphire sky lighting, refraction and platform optics are wired into the live scene', () => {
  const hero = read('Screens/SapphireHeroScene.swift');
  const preview = read('Screens/SapphirePreview.swift');
  assert.match(hero, /static let skyPanorama = panorama\(sky\)/);
  assert.match(hero, /scene\.lightingEnvironment\.contents = skyPanorama/);
  for (const branch of ['heroKind == .cinema || heroKind == .conversation', 'headphones', 'whale, let crystal = SapphireHeroBuilder.makeWhale()']) {
    const start = preview.indexOf('else if ' + branch + ' {');
    assert.notEqual(start,-1,branch);
    assert.match(preview.slice(start,preview.indexOf('} else',start)),/SapphireHeroArt\.lightSky\(scene\)/);
  }
  assert.equal(hero.match(/refract\(-crystalV, crystalN,/g)?.length, 3);
  assert.match(hero, /refract\(-waterV, waterN,/);
  assert.match(hero, /bottomRim\.name = "lowerBevel"/);
  assert.match(hero, /guard state\.strength > 0 else \{ return nil \}/);
  assert.match(hero, /time - state\.start >= 2\.5/);
  assert.match(hero, /float2\(-dir\.y, dir\.x\)/);
});

test('The full whale mirrors through the same tilted plane as the water mesh', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  assert.match(scene, /let reflectWhale = breach && quality == \.full/);
  assert.match(scene, /if reflectWhale \{ attachMirror\(to: whale\) \}/);
  assert.match(scene, /static let mirrorGeometry = whaleBend/);
  assert.match(scene, /mirrored = worldPoint - 2\.0 \* elevation \* poolN/);
  assert.match(scene, /waterDisc\(radius: poolRadius/);
  assert.match(scene, /platform\.eulerAngles\.x = platformTilt/);
  assert.match(scene, /water\.position\.y = waterLevel/);
  assert.match(scene, /for name in \["water", "poolReflection"\]/);
  assert.match(scene, /mirror\.renderingOrder = 7/);
  assert.match(scene, /water\.renderingOrder = 8/);
  assert.match(scene, /part\.addChildNode\(mirror\)/);
  const shader = scene.slice(scene.indexOf('private static let mirrorPlane'), scene.indexOf('private static func attachMirror'));
  assert.ok(shader.includes('\\(poolRadius)') && shader.includes('\\(waterLevel)'));
  assert.ok(!shader.includes('\\\\('), 'Metal should receive interpolated constants');
});

test('Cloud volumes and sun shafts are limited to full-quality sky scenes', () => {
  const hero = read('Screens/SapphireHeroScene.swift');
  assert.match(hero, /if exhibit\?\.usesClouds != false \{[\s\S]*?let volumetric = quality == \.full/);
  assert.match(hero, /if volumetric \{\s+addCloudVolumes\(to: root\)\s+if exhibit == nil \{ addSunlight/);
  assert.match(hero, /mist\.writesToDepthBuffer = false/);
  assert.match(hero, /mist\.shaderModifiers = \[\.surface: cloudVolumeSurface\]/);
  assert.match(hero, /volumetric \? layer.count \/ 2 : layer.count/);
  assert.match(hero, /transmission \*= 1\.0 - opacity/);
});

test('Each whale part is closed with outward winding and consistent surface normals', () => {
  const folder = 'Assets.xcassets/SapphireWhale.dataset/';
  const parts = JSON.parse(read(folder + JSON.parse(read(folder+'Contents.json')).data[0].filename));
  const dot = (a,b) => a.reduce((sum,x,i) => sum + x*b[i], 0);
  for (const {name, vertices, indices, normals} of parts) {
    const edges = new Set();
    let volume = 0;
    for (let i=0; i<indices.length; i+=3) {
      const face = indices.slice(i,i+3);
      for (let k=0; k<3; k++) {
        const key = face[k] + ':' + face[(k+1)%3];
        assert.ok(!edges.has(key), name + ' duplicate directed edge ' + key);
        edges.add(key);
      }
      const [a,b,c] = face.map(j => vertices.slice(j*3,j*3+3));
      const u = b.map((x,k)=>x-a[k]), v = c.map((x,k)=>x-a[k]);
      const n = [u[1]*v[2]-u[2]*v[1], u[2]*v[0]-u[0]*v[2], u[0]*v[1]-u[1]*v[0]];
      volume += dot(a,n);
      const avg = [0,1,2].map(k => face.reduce((t,j) => t + normals[3*j+k],0));
      assert.ok(dot(n,avg)>0, name + ' face ' + i/3);
    }
    for (const edge of edges) assert.ok(edges.has(edge.split(':').reverse().join(':')), name+' open edge');
    assert.ok(volume > 0, name+' is inside out');
  }
});

test('Sapphire ring, pulse and trailing light share one elliptical path', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  const orbit = scene.slice(scene.indexOf('// MARK: Orbit'),scene.indexOf('// MARK: Environment'));
  assert.match(orbit,/ellipse.addChildNode\(carrier\)/);
  assert.match(orbit,/carrier.addChildNode\(ring\)/);
  assert.match(orbit,/carrier.addChildNode\(glint\)/);
  assert.match(orbit,/ellipse.scale = SCNVector3\(1, 1, 0.62\)/);
  assert.match(orbit,/glint.position = SCNVector3\(orbitRadius, 0, 0\)/);
  assert.doesNotMatch(orbit,/scn_frame.time/);
  assert.match(orbit,/if quality.animates/);
  assert.match(orbit,/material.readsFromDepthBuffer = true/);
  assert.match(orbit,/motes.loops = false/);
  assert.match(orbit,/guard quality == .full, let water/);
  assert.match(orbit,/trailing: true/);
  assert.match(scene,/guard animate else \{\s+coordinator.lastPulse = pulse\s+coordinator.lastTap = taps/);
});

test('Crystal touch feedback stays local and lets buttons, menus and scrolling handle input', () => {
  const dim = read('Theme/SapphireDimensional.swift');
  const observer = dim.slice(dim.indexOf('private final class CrystalObserver'), dim.indexOf('private struct CrystalResponse'));
  for (const flag of ['cancelsTouchesInView', 'delaysTouchesBegan', 'delaysTouchesEnded'])
    assert.ok(observer.includes('observer.' + flag + ' = false'));
  assert.match(observer, /canPrevent.*\{ false \}/);
  assert.match(observer, /converter\.localLocation/);
  assert.match(observer, /CrystalContact\.isSwipe/);
  assert.doesNotMatch(observer, /\.state = \.(began|changed|recognized)|addGestureRecognizer/);
  assert.equal(dim.match(/\.modifier\(CrystalResponse\(/g)?.length, 2);
  assert.match(dim, /!plain && !reduceMotion && !voiceOver && contrast == \.standard && phase == \.active/);
  assert.match(dim, /\.onDisappear \{ contact = nil \}/);
});

test('Home uses a shared local summit badge and keeps profile, notifications and search accessible', () => {
  const header = theme.slice(theme.indexOf('struct SapphireProfileBadge'), theme.indexOf('struct ObsidianSectionHeader'));
  assert.match(header, /Image\("SapphireRail"\)/);
  assert.match(header, /Button\(action: openProfile\)[\s\S]*SapphireProfileBadge\(diameter: 38\)[\s\S]*\.frame\(width: Layout.minTap, height: Layout.minTap\)/);
  assert.match(header, /\.accessibilityLabel\("Profile"\)/);
  assert.match(header, /\.contextMenu[\s\S]*action: openNotifications[\s\S]*\.accessibilityAction\(named: "Notifications"\)/);
  assert.match(header, /"Search QuietFeed", action: toggleSearch/);
  assert.match(read('Screens/HomeCards.swift'), /struct HomeProfileSheet[\s\S]*SapphireProfileBadge\(diameter: 44\)/);
});

test('Home gives the scrolling and fixed channel pickers independent selection animations', () => {
  const picker = home.slice(home.indexOf('private var channelPicker'), home.indexOf('private var statusStrip'));
  assert.match(picker, /channelButtons\(in: fixedSelection\)[\s\S]*channelButtons\(in: scrollingSelection\)/);
  assert.match(picker, /matchedGeometryEffect\(id: "channel", in: channelSelection\)/);
  assert.match(picker, /reduceMotion \|\| simpleChannels \? nil/);
  assert.match(picker, /selected \? \.isSelected : \[\]/);
});

test('Sidebar and dock share the same navigation actions and yield to playback', () => {
  const tabs = read('App/RootView.swift');
  const bar = read('Theme/UnifiedFooter.swift');
  assert.deepEqual([...tabs.matchAll(/footerItem\(\.\w+, title: "(\w+)"/g)].map(m => m[1]),
                   ['Home', 'Filters', 'Blocking', 'Stats', 'Library', 'Settings']);
  assert.match(tabs,/if viewport.mode == \.sidebar && !isCovered \{\s+SapphireSidebar\(items: footerItems/);
  assert.match(tabs,/if !isKeyboardVisible && !isCovered && viewport.mode != \.sidebar \{\s+UnifiedFooter\(items: footerItems\)/);
  for (const source of [tabs, bar]) {
    assert.match(source,/Button\(action: item.action\)/);
    assert.match(source,/\.accessibilityAddTraits\(item\.isActive \? \.isSelected : \[\]\)/);
  }
  assert.match(bar,/reduceMotion \|\| usesPlainSurface \? nil/);
  assert.match(bar,/minWidth: UnifiedFooterMetrics.minimumTouchTarget/);
});

test('Adaptive Home exposes the live preview, audio history and a single persistent provider overlay', () => {
  const root = read('App/RootView.swift');
  assert.match(home,/Label\("3D Preview", systemImage: "cube.transparent.fill"\)/);
  assert.match(home,/let split = viewport.phoneWide && showHomeHero && !highlightsCollapsed && !showAllApps/);
  assert.match(home,/Channel.listen.includes\(.*platformID\)[\s\S]*?ForEach\(tracks\)[\s\S]*?openHistory\(item\)/);
  assert.match(home,/count: viewport.cardCount, span: 1/);
  assert.equal(root.match(/PlatformScreen\(platform: platform/g)?.length,1);
  assert.match(root,/\.id\(session.openID\)/);
  assert.doesNotMatch(root + home,/\.id\(viewport/);
});

test('Reduce Motion freezes the live hero as one fixed render, and Home shelf sheets close with Done', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  assert.match(scene,/if reduceMotion \|\| lowPower \|\| thermal == \.serious \{ return \.frozen \}/);
  assert.match(scene,/\} else if quality == \.frozen \{\s+SapphireHeroFrozenFrame\(/);
  const frozen = scene.slice(scene.indexOf('private struct SapphireHeroFrozenFrame'), scene.indexOf('private struct SapphireHeroStage'));
  assert.match(frozen,/snapshot\(atTime: 0,/);
  assert.doesNotMatch(frozen,/SCNView|isPlaying = true/);
  assert.match(home,/LibraryShelfScreen\(scope: selected\)\s+\.toolbar \{[\s\S]{0,200}?Button\("Done"\) \{ shelf = nil \}/);
  const library = read('Screens/UniversalLibraryScreen.swift');
  assert.match(library,/@ScaledMetric\(relativeTo: \.subheadline\) private var iconWidth/);
  assert.match(library,/\.frame\(width: iconWidth\)/);
});

test('Full-quality sun shafts and cloud volumes write premultiplied colour, and preview models use the hero lights (QF-UI-028)', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  const sun = scene.slice(scene.indexOf('static let sunlightSurface'), scene.indexOf('private static func addSunlight'));
  assert.match(sun,/_surface\.diffuse = float4\(float3\(1\.0, 0\.91, 0\.82\) \* shaftAlpha, shaftAlpha\)/);
  const cloud = scene.slice(scene.indexOf('static let cloudVolumeSurface'), scene.indexOf('private static func addCloudVolumes'));
  assert.match(cloud,/_surface\.diffuse = float4\(radiance, coverage\) \* 0\.87/);
  assert.doesNotMatch(cloud,/radiance \/ max\(coverage/);
  assert.match(scene,/\n    static func addLights\(to root: SCNNode\)/);
  const preview = read('Screens/SapphirePreview.swift');
  assert.match(preview,/if heroModel \{ SapphireHeroBuilder\.addLights\(to: scene\.rootNode\) \}/);
  assert.match(preview,/\] where !heroModel \{/);
});

test('The Listen headphones use a finely tessellated headband, end yokes and filled ear cushions (QF-UI-029)', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  const phones = scene.slice(scene.indexOf('static func makeHeadphones'), scene.indexOf('// MARK: Lights'));
  assert.match(phones,/path\.flatness = 0\.004\s+let arch = SCNShape\(path: path/);
  assert.match(phones,/SCNBox\(width: 0\.18, height: 0\.24, length: 0\.36, chamferRadius: 0\.07\)/);
  assert.match(phones,/let cloth = piece\(SCNSphere\(radius: 0\.36\)/);
});

test('The platform glass is unlit, mostly clear blue and premultiplied so it no longer reads as a white pedestal (QF-UI-029)', () => {
  const scene = read('Screens/SapphireHeroScene.swift');
  const glass = scene.slice(scene.indexOf('static let glassSurface'), scene.indexOf('private static func addPlatform'));
  assert.match(glass,/float glassA = 0\.05 \+ fres \* 0\.2;\s+_surface\.diffuse = float4\(mix\(float3\(0\.5, 0\.62, 1\.0\), spectral, fres\) \* glassA, glassA\);/);
  const platform = scene.slice(scene.indexOf('private static func addPlatform'), scene.indexOf('// Recessed rippling water'));
  assert.equal(platform.match(/lightingModel = \.constant/g)?.length, 2);
  assert.doesNotMatch(platform,/physicallyBased/);
});

test('Home "All apps" and "Show highlights" put their 44 pt hit area inside the label, and Watch Later\'s empty text points elsewhere', () => {
  assert.match(home,/Label\("Show highlights", systemImage: "chevron\.down"\)\s+\.frame\(maxWidth: \.infinity, minHeight: Layout\.minTap\)\s+\.contentShape\(Rectangle\(\)\)/);
  assert.match(home,/Text\(showAllApps \? "Close" : "All apps ↗"\)\s+(\/\/[^\n]*\s+)?\.frame\(minWidth: Layout\.minTap, minHeight: Layout\.minTap\)\s+\.contentShape\(Rectangle\(\)\)/);
  assert.doesNotMatch(home,/\}\.font\(\.subheadline\.bold\(\)\)\.frame\(minHeight: Layout\.minTap\)/);
  const library = read('Screens/UniversalLibraryScreen.swift');
  assert.match(library,/case \.saved: "Use Add to Watch Later on a title to save it here\."/);
});

test('Temporary mini-player and Reels controls stay visible for VoiceOver and Switch Control (QF-UI-020)', () => {
  const platform = read('Screens/PlatformScreen.swift');
  assert.match(platform,/@Environment\(\\\.accessibilitySwitchControlEnabled\) private var switchControlEnabled/);
  assert.match(platform,/isFacebookReels && \(reelControlsShown \|\| voiceOverEnabled \|\| switchControlEnabled\)/);
  assert.match(platform,/guard !voiceOverEnabled, !switchControlEnabled else \{ return \}\s+miniControlsHideTask/);
});

test('Watch uses the same local sunset and cinematic crop across Home and preview', () => {
  const hero = read('Screens/SapphireHeroScene.swift');
  const stage = read('Screens/SapphirePreview.swift');
  assert.match(hero,/if kind == \.cinema \{[\s\S]*?Image\(uiImage: SapphireHeroBuilder.sunset\)/);
  assert.match(hero,/scaledToFill\(\).frame\(width: 960, height: 540\).clipped\(\)/);
  for (const source of [hero,stage]) assert.ok(source.includes('SapphireCinemaCover.render(image)'));
  assert.match(stage,/guard presented, thermal != \.critical else \{ return false \}/);
  assert.match(stage,/activity.needsCover\(showingArtwork: !useModel/);
  assert.match(stage,/image.resizable\(\).scaledToFit\(\).frame\(width: 960, height: 600\)/);
});
