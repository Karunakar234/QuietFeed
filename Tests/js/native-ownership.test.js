// Build-free source guards for native async ownership boundaries.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const read = name => fs.readFileSync(path.resolve(__dirname, '../..', name), 'utf8');
const webModel = read('QuietFeed/Web/WebModel.swift');
const platformScreen = read('QuietFeed/Screens/PlatformScreen.swift');
const browserSessions = read('QuietFeed/Screens/BrowserSessionScreens.swift');
const playerSession = read('QuietFeed/Web/PlayerSession.swift');
const models = read('QuietFeed/Models/Models.swift');
const footerMetrics = read('QuietFeed/Theme/UnifiedFooterMetrics.swift');
const footer = read('QuietFeed/Theme/UnifiedFooter.swift');

function body(source, anchor, nextAnchor) {
  const start = source.indexOf(anchor);
  assert.notEqual(start, -1, anchor);
  const end = source.indexOf(nextAnchor, start + anchor.length);
  assert.notEqual(end, -1, nextAnchor);
  return source.slice(start, end);
}

test('YouTube countdown rechecks ownership after WebKit and preserves the queue on cancellation', () => {
  const ui = body(platformScreen, 'private var allowsQueuePresentation: Bool', 'private var queuePanel:');
  for (const guard of ['autoAdvanceQueue', 'scenePhase == .active', 'connectivity.isOnline',
    '!session.isMinimized', 'model?.isPictureInPictureActive == false', 'model.isVideoFullscreen == request.fullscreen',
    'session.isVideoFullscreen == request.fullscreen', 'WebModel.keepsVideoFullscreenInWindow',
    'fullscreenPlayer.isScreenLocked', 'fullscreenPlayer.toolsVisible',
    'session.sleepDeadline', 'focus.blocksPlatforms', 'ObjectIdentifier(model) == request.owner',
    'queueRepeat.next(in: videoQueue, current: request.current)?.id == request.next.id', 'request.mode == queueRepeat', 'session.playbackSnapshot.generation == request.generation']) {
    assert.ok(ui.includes(guard), guard);
  }
  assert.match(ui, /Button\("Cancel"\) \{ pendingNext = nil \}/);
  assert.match(ui, /seconds\(4\)[^]*pendingNext = nil/);
  assert.match(ui, /await model.canAdvanceYouTubeQueue[^]*!Task.isCancelled, pendingNext\?\.token == request.token[^]*guard ready, canShowNext\(request\) else \{ pendingNext = nil; return \}/);
  assert.match(ui, /guard ready, canShowNext[^]*if request.next.id == request.current.id[^]*await model.replayEndedYouTubeVideo[^]*return\s+\}\s+pendingNext = nil\s+videoQueue = queueRepeat.consuming[^]*model.openQueuedVideo\(request.next.url, restoreFullscreen: request.fullscreen\)/);
  assert.equal(ui.match(/videoQueue = queueRepeat.consuming/g).length, 1);
  const bridge = body(webModel, 'func canAdvanceYouTubeQueue(', 'func youtubeQueueCards(');
  assert.match(bridge, /guard stillCurrent\(\)[^]*await webView.callAsyncJavaScript[^]*return stillCurrent\(\)/);
  assert.match(body(webModel, 'func pauseForListeningBreak()', 'func park('), /queueCompletion = nil/);
});

test('QF-236 saved-page metadata rejects navigation and teardown after await', () => {
  const method = body(webModel, 'func currentSavedVideoMetadata(', 'func setPlaybackProgressHandler(');
  const awaitAt = method.indexOf('await webView.callAsyncJavaScript');
  const ownershipAt = method.indexOf('webView.url == currentURL', awaitAt);
  const returnAt = method.indexOf('return (pageLink, title)');
  assert.ok(awaitAt >= 0 && ownershipAt > awaitAt && returnAt > ownershipAt);
  assert.match(method.slice(awaitAt, returnAt), /!Task\.isCancelled/);
  assert.match(method.slice(awaitAt, returnAt), /!hasShutdown/);
  assert.match(method.slice(awaitAt, returnAt), /activeTab == nil/);
});

test('QF-236 Save Current Page rejects a replaced model or account after await', () => {
  const method = body(platformScreen, 'private func saveCurrentPage()', 'private func presentSaveFeedback(');
  const captureAt = method.indexOf('guard let sourceModel = model');
  const awaitAt = method.indexOf('await sourceModel.currentSavedVideoMetadata');
  const ownerAt = method.indexOf('model === sourceModel', awaitAt);
  const insertAt = method.indexOf('context.insert(');
  assert.ok(captureAt >= 0 && awaitAt > captureAt && ownerAt > awaitAt && insertAt > ownerAt);
  assert.match(method.slice(ownerAt, insertAt), /session\.activeDataStoreID == sourceAccountID/);
  assert.match(method.slice(ownerAt, insertAt), /sourceModel\.dataStoreID == sourceAccountID/);
});

test('QF-236 playback status accepts events only from the owned main web view', () => {
  const branch = body(webModel, 'case "playbackStatus":', 'case "buffering":');
  const guardAt = branch.indexOf('guard message.webView === webView');
  const mutationAt = branch.indexOf('playbackPosition =');
  assert.ok(guardAt >= 0 && mutationAt > guardAt);
  assert.match(branch.slice(guardAt, mutationAt), /message\.frameInfo\.isMainFrame/);
});

test('My Videos keeps typed and voice queries separate from YouTube submissions and suggestions', () => {
  const bar = body(platformScreen, 'private struct PlatformSearchBar:', 'private struct YouTubeLibraryResults:');
  assert.ok(bar.includes('let field = searchingLibrary ? $libraryQuery : $query'));
  assert.match(bar, /VoiceSearchButton\(query: field\)\s*\.id\(searchingLibrary\)/);
  assert.match(bar, /if searchingLibrary \{ focused = false \} else \{ run\(query\) \}/);
  assert.match(bar, /if local \{ loader\?\.cancel\(\) \}/);
  assert.equal(bar.match(/guard !searchingLibrary else \{ return \}/g).length, 2);
  assert.doesNotMatch(bar, /(?:update|run|handOffToProvider|websiteSearch)\(libraryQuery/);
  assert.match(bar, /guard !searchingLibrary, !submittedSearch/);
});

test('local YouTube matches require the active account and respect offline, focus and history controls', () => {
  const local = body(platformScreen, 'private struct YouTubeLibraryResults:', 'private struct PlaybackDiagnosticsSheet:');
  assert.match(local, /session\.activeDataStoreID == accountID/);
  assert.match(local, /history: remember && rememberYouTube \? history : \[\]/);
  assert.match(local, /\$0\.platformID == "youtube" && \$0\.accountID == owner/);
  assert.match(local, /guard active, connectivity\.isOnline, !\(focus\.isActive && focus\.blocksPlatforms\)/);
  assert.match(local, /session\.open\(platform, at: row\.url, resumePosition: row\.resume/);
  assert.doesNotMatch(local, /trackSearchLaunch|providerSuggestions|AsyncImage|URLSession|\.record\(/);
});

test('Continue Watching applies account and provider scope before limiting and restarts explicitly', () => {
  const home = read('QuietFeed/Screens/HomeScreen.swift');
  const library = read('QuietFeed/Models/SavedLibrary.swift');
  assert.match(home, /PlaybackHistoryItem\.continueWatching\(playbackHistory, platformIDs: Set\(channelApps\.map/);
  assert.match(library, /static func continueWatching[\s\S]*platformIDs\.contains\(item\.platformID\)[\s\S]*seen\.insert\(item\.contentKey\)[\s\S]*result\.count == 8/);
  assert.match(home, /pendingResume\?\.key == item\.contentKey, pendingResume\?\.account == item\.accountID/);
  assert.match(home, /restart: \{ openHistory\(item, start: 0\) \}/);
  assert.match(platformScreen, /if resumePosition == nil,\s*let ready = session\.takePreloaded/);
});

test('YouTube resume retains the requested position and rechecks ownership before delayed attempts', () => {
  assert.match(webModel, /initialResume = \(position, initialPlaybackShouldPlay\)/);
  assert.match(webModel, /restoreYouTubeWatch\(startURL, position: requested\.position, shouldPlay: shouldPlay\)/);
  const method = body(webModel, 'private func restoreYouTubeWatch(', 'private func cancelAuthCheck()');
  assert.match(method, /canonicalKey == link\.canonicalKey/);
  assert.match(method, /self\.audioRecoveryGeneration == generation, self\.recoveryGeneration\.isCurrent\(navigation\),\s*self\.webView\.url == page/);
  assert.match(method, /guard result as\? String == "waiting" else \{ return \}/);
});

test('QF-247 interruption resume rechecks tab handoff after async play', () => {
  const method = body(webModel, 'private func resumeAfterInterruption(', '\n    /// One resume attempt.');
  assert.match(method, /let recoveryID = UUID\(\)\.uuidString\s*for \(attempt, delay\)/);
  assert.match(method, /"recoveryID": recoveryID, "attempt": attempt,\s*"hasRetry": attempt \+ 1 < PlaybackContinuity\.resumeAttemptDelays\.count/);
  assert.match(method, /guard result != \.superseded else \{ return \}/);
  assert.match(method, /guard result != \.pending else \{ return \}\s*if result == \.playing/);
  const awaitAt = method.indexOf('await self.webView.callAsyncJavaScript');
  const resultAt = method.indexOf('let result = PlaybackContinuity.AttemptResult', awaitAt);
  assert.ok(awaitAt >= 0 && resultAt > awaitAt);
  const guard = method.slice(awaitAt, resultAt);
  assert.match(guard, /!self\.isParkedForAudioRecovery/);
  assert.match(guard, /self\.activeTab == nil/);
  assert.match(guard, /!self\.systemAudioInterruptionActive/);
  assert.match(guard, /self\.audioRecoveryGeneration == generation/);
  assert.match(guard, /self\.webView\.url == interruptedURL/);
  const failureAt = method.indexOf('self.diagnostics.record(.resumeFailed)');
  assert.ok(failureAt > resultAt);
  const failureGuard = method.slice(method.lastIndexOf('guard let self', failureAt), failureAt);
  assert.match(failureGuard, /!self\.isParkedForAudioRecovery/);
  assert.match(failureGuard, /self\.activeTab == nil/);
  assert.match(failureGuard, /!self\.systemAudioInterruptionActive/);
  assert.match(failureGuard, /self\.webView\.url == interruptedURL/);
});

test('foreground mini video relies on one monitor and requires two consecutive misses', () => {
  const active = body(webModel, 'func applicationBecameActive(', 'private func pictureInPictureDidStop(');
  assert.doesNotMatch(active, /checkMiniVideo|onMissingVideo/);
  assert.match(active, /if !miniPlayerMode \{ setMiniPlayerMode\(false\) \}\s*exitPictureInPicture\(\)/);
  assert.match(platformScreen, /\.task\(id: miniVideoKey\) \{ await monitorMiniVideo\(\) \}/);
  const key = body(platformScreen, 'private var miniVideoKey:', 'private func monitorMiniVideo()');
  assert.match(key, /scenePhase == \.active, session\.isMinimized, session\.platform\?\.id == platform\.id/);
  assert.match(key, /!model\.isPictureInPictureActive, !model\.isVideoFullscreen,\s*model\.activeTab == nil/);
  assert.match(key, /owner: ObjectIdentifier\(model\), generation: session\.playbackSnapshot\.generation/);
  const monitor = body(platformScreen, 'private func monitorMiniVideo()', 'private func checkMiniTransport()');
  assert.match(monitor, /Task\.sleep\(for: \.seconds\(1\)\)[\s\S]*guard !Task\.isCancelled, miniVideoKey == key else \{ return \}\s*let valid = await model\.checkMiniVideo\(\)\s*guard !Task\.isCancelled, miniVideoKey == key else \{ return \}/);
  assert.match(monitor, /misses = valid \? 0 : misses \+ 1\s*if misses >= 2 \{ expand\(\); return \}/);
});

test('a replacement web model gets the current path before the next network change', () => {
  assert.match(platformScreen, /\.onChange\(of: model\.map \{ ObjectIdentifier\(\$0\) \}, initial: true\) \{ _, _ in\s*model\?\.connectivityChanged\(isOnline: connectivity\.isOnline\)/);
  const reconnect = body(webModel, 'func connectivityChanged(isOnline:', 'extension WebModel: WKNavigationDelegate');
  assert.match(reconnect, /guard !hasShutdown else \{ return \}\s*pathOnline = isOnline/);
  assert.match(reconnect, /guard isOnline, state == \.offline else \{ return \}\s*failedAttempts = 0\s*reload\(\)/);
});

test('page retry checks navigation ownership and connectivity again after backoff', () => {
  const failure = body(webModel, 'private func fail(_ error:', 'func connectivityChanged(isOnline:');
  assert.match(failure, /attempt: failedAttempts, pathOnline: pathOnline/);
  const retry = body(failure, 'case .retry(let delay):', 'case .fail:');
  assert.match(retry, /Task\.sleep\(for: delay\)\s*guard !Task\.isCancelled, let self, !self\.hasShutdown,\s*self\.recoveryGeneration\.isCurrent\(generation\), case \.loading = self\.state/);
  assert.match(retry, /guard self\.pathOnline != false else \{[\s\S]*self\.state = \.offline\s*return\s*\}\s*self\.reload\(\)/);
  const start = body(webModel, 'didStartProvisionalNavigation navigation:', 'didFinish navigation:');
  assert.match(start, /recoveryGeneration\.invalidate\(\)\s*retryTask\?\.cancel\(\)\s*retryTask = nil/);
});

test('YouTube queue inspection stays on the original page and opens only validated watch links', () => {
  const method = body(webModel, 'func youtubeQueueCards()', 'func setPlaybackProgressHandler(');
  assert.match(method, /platform\.id == "youtube"[\s\S]*contentWorld: \.defaultClient/);
  assert.match(method, /!Task\.isCancelled, !hasShutdown, activeTab == nil, webView\.url == page/);
  assert.match(method, /QueueCard\.validID\(id\)[\s\S]*WatchLaterLinkValidator\.validate[\s\S]*link\.hasStableContentID/);
  const reader = body(platformScreen, 'private func readQueueCards()', 'private func queueLabel(');
  assert.match(reader, /await model\.youtubeQueueCards\(\)[\s\S]*queueRequest == request, showQueue, self\.model === model,\s*session\.playbackSnapshot\.generation == generation/);
  const suggestions = body(platformScreen, 'private func queueSuggestion(', 'private var queuePanel:');
  assert.match(suggestions, /!videoQueue\.contains[\s\S]*videoQueue\.append\(video\)/);
  assert.match(suggestions, /!videoQueue\.contains[^]*videoQueue\.insert\(video, at: 0\)/);
  assert.doesNotMatch(suggestions, /model\.open|playerCommand|\.play\(/);
  assert.match(platformScreen, /if queueArtworkEnabled, connectivity\.isOnline,[\s\S]*SearchThumbnail\(url: url, platformID: "youtube"\)/);
});

test('QF-247 background handoff resumes only one media owner', () => {
  const method = body(webModel, 'func continuePlaybackInBackground()', '\n    /// Called when a switch changes');
  const scriptAt = method.indexOf('var candidates = []');
  const guardAt = method.indexOf('if (candidates.length !== 1) return 0;', scriptAt);
  const resumeAt = method.indexOf('media.play().catch', guardAt);
  assert.ok(scriptAt >= 0 && guardAt > scriptAt && resumeAt > guardAt);
  assert.match(method.slice(scriptAt, guardAt), /candidates\.push\(\{media: media, previous: previous\}\)/);
  assert.match(method.slice(guardAt, resumeAt), /var candidate = candidates\[0\]/);
  assert.match(method, /guard let backgroundPageURL = webView\.url/);
  assert.match(method, /self\.webView\.url == backgroundPageURL/);
  assert.match(method, /media\.isConnected/);
  assert.match(method, /media\.ownerDocument !== document/);
  assert.match(method, /data-preview="true"/);
  assert.match(method, /\.ad-showing/);
});

test('mini commands serialize input and expire only on the same foreground player', () => {
  const transport = body(platformScreen, 'private func checkMiniTransport()', 'private func miniControls(size:');
  assert.match(transport, /guard miniCommand == nil, let key = miniVideoKey/);
  assert.equal(transport.match(/miniCommand\?\.id == command\.id, command\.key == miniVideoKey/g).length, 2);
  assert.match(transport, /Task\.sleep\(for: \.seconds\(4\)\)[\s\S]*miniCommand = nil\s*expand\(\)/);
  assert.equal(transport.match(/await model\.checkMiniVideo/g).length, 1);
  const controls = body(platformScreen, 'private func miniControls(size:', 'private func revealMiniControls()');
  assert.match(controls, /size\.height >= 2 \* Layout\.minTap \+ 8/);
  assert.match(controls, /ProgressView\(value: progress\)[\s\S]*\.allowsHitTesting\(false\)/);
  for (const seconds of ['-10','10']) assert.equal(controls.split('sendMiniCommand('+seconds+')').length,3);
});

test('QF-ACCESS mini-player exposes an accessible corner reposition action', () => {
  const mini = body(platformScreen, 'private func miniControls(size:', '\n    private var miniControlBar');
  assert.ok(mini.includes('.accessibilityValue("Position: \\(miniCorner.accessibilityLabel)")'));
  assert.match(mini, /accessibilityAction\(named: "Move to next corner"\)/);
  assert.match(platformScreen, /var next: MiniCorner/);
  assert.match(platformScreen, /withAnimation\(Motion\.gentle, update\)/);
  assert.match(platformScreen, /miniCornerDefaultsKey\(platform\.id\)/);
  assert.match(platformScreen, /UserDefaults\.standard\.set\(corner\.rawValue, forKey: Self\.miniCornerDefaultsKey\(platform\.id\)\)/);
  assert.match(platformScreen, /var rawValue: String/);
  assert.match(platformScreen, /let leadingIsLeft = direction == \.leftToRight/);
  assert.match(platformScreen, /isLeading: direction == \.leftToRight/);
  assert.match(platformScreen, /EdgeControlsPlacement\.center\(shownEdgeCorner, in: area\.size, rightToLeft: rtl\)/);
  assert.match(platformScreen, /EdgeControlsPlacement\.nearest\([\s\S]*rightToLeft: direction == \.rightToLeft/);
  assert.match(platformScreen, /onMove: \{ moveEdgeControls\(to: edgeCorner\.next\) \}/);
  assert.ok(platformScreen.includes('accessibilityValue: "Position: \\(edgeCorner.accessibilityLabel)"'));
  assert.match(platformScreen, /var accessibilityValue: String\? = nil/);
  assert.match(platformScreen, /accessibilityAction\(named: "Move to next corner"\)/);
});

test('QF-ACCESS music dock exposes current play state to assistive controls', () => {
  const dock = body(platformScreen, 'private struct MusicDock: View', '\n/// Back for YouTube');
  const play = body(dock, 'private var playButton:', '\n    private var closeButton:');
  assert.match(play, /accessibilityValue\(state\.playing \? "Playing" : "Paused"\)/);
  assert.match(play, /accessibilityHint\(state\.playing \? "Double-tap to pause" : "Double-tap to play"\)/);
});

test('dock skips block overlapping commands and restart the existing inspection task', () => {
  const send = body(platformScreen, 'private func playerCommand(', 'private func refreshDock()');
  assert.match(send, /dockState\?\.token == token,[\s\S]*dockSkipPhase == \.ready[\s\S]*dockSkipPhase = \.sending[\s\S]*await model\.playerAction/);
  assert.match(send, /dockSkipPhase = result == "ok" \? \.refreshing : \.ready\s*dockRefreshRevision &\+= 1/);
  assert.ok(platformScreen.includes('.task(id: DockRefreshKey(phase: scenePhase, revision: dockRefreshRevision))'));
  const poll = body(platformScreen, 'private func refreshDock()', 'private var queuePanel');
  assert.match(poll, /await model\.musicState\(\)[\s\S]*revision == dockRefreshRevision, dockSkipPhase != \.sending[\s\S]*dockState = state\s*dockSkipPhase = \.ready/);
  const expand = body(platformScreen, '.onChange(of: session.isMinimized)', '.onChange(of: scenePhase)');
  assert.match(expand, /dockState = nil\s*dockSkipPhase = \.ready\s*dockRefreshRevision &\+= 1/);
});

test('stalled dock skips have a foreground deadline bound to the original request', () => {
  const recovery = body(platformScreen, 'private func recoverStalledSkip(', 'private func refreshDock()');
  assert.ok(platformScreen.includes('let request = scenePhase == .active ? pendingSkip : nil'));
  assert.match(platformScreen, /\.task\(id: request\) \{\s*if let request \{ await recoverStalledSkip\(request\)/);
  assert.ok(platformScreen.includes('DockSkipRequest(owner: ObjectIdentifier(model), generation: generation)'));
  const checks = body(recovery, 'try await Task.sleep(for: .seconds(4))', 'dockRefreshRevision &+= 1');
  for (const condition of ['!Task.isCancelled', 'pendingSkip == request', 'dockSkipPhase != .ready',
    'scenePhase == .active', 'session.isMinimized', 'ObjectIdentifier(model) == request.owner',
    'session.platform?.id == platform.id', 'session.playbackSnapshot.generation == request.generation']) {
    assert.ok(checks.includes(condition), condition);
  }
  assert.match(recovery, /dockRefreshRevision &\+= 1\s*pendingSkip = nil\s*dockSkipPhase = \.ready\s*expand\(\)/);
  assert.doesNotMatch(recovery, /playerAction|playerCommand/);
});

test('skip deadlines are cleared on failure, fresh state, expansion and account release', () => {
  for (const [start, end] of [
    ['private func playerCommand(', 'private func recoverStalledSkip('],
    ['private func refreshDock()', 'private var queuePanel'],
    ['.onChange(of: session.isMinimized)', '.onChange(of: scenePhase)'],
    ['private func releaseAccountStore(', 'private var musicProvider']
  ]) assert.ok(body(platformScreen, start, end).includes('pendingSkip = nil'), start);
});

test('compact music skips respect provider availability and track ownership', () => {
  const dock = body(platformScreen, 'private struct MusicDock: View', '\n/// Back for YouTube');
  const compact = body(dock, 'if transport == .menu', 'let layout = window.stacked');
  assert.match(compact, /Menu \{[\s\S]*skipActions[\s\S]*Button\("Close music player"/);
  assert.match(compact, /transport == \.full[\s\S]*disabled\(!state.previous\)\s*playButton[\s\S]*disabled\(!state.next\)/);
  assert.ok(compact.includes('.contextMenu { skipActions }'));
  assert.ok(compact.includes('.accessibilityActions { skipActions }'));
  for (const action of ['previous', 'next']) {
    const branch = body(dock, 'if state.' + action + ' {', '\n        }');
    assert.ok(branch.includes('command(.' + action + ', 0, state.token)'));
  }
});

test('a retired music slider cannot display or commit a different track’s drag', () => {
  const dock = body(platformScreen, 'private struct MusicDock: View', '\n/// Back for YouTube');
  assert.ok(dock.includes('dragToken == state.token ? (drag ?? state.position) : state.position'));
  assert.match(dock, /if !editing, let drag, let dragToken, dragToken == state.token \{\s*command\(\.seek, drag, dragToken\)/);
});

test('hiding the music slider discards unfinished seeking', () => {
  const dock = body(platformScreen, 'private struct MusicDock: View', '\n/// Back for YouTube');
  assert.match(dock, /\.onChange\(of: showsProgress && state.seekable\)[^{]*\{ _, visible in\s*if !visible \{ drag = nil; dragToken = nil \}/);
});

test('QF-ACCESS music seek control exposes a spoken time range', () => {
  const dock = body(platformScreen, 'private struct MusicDock: View', '\n/// Back for YouTube');
  const seek = body(dock, 'Slider(value:', '\n                    } else {');
  assert.match(seek, /accessibilityLabel\("Playback position"\)/);
  assert.match(seek, /accessibilityValue\(/);
  assert.match(seek, /NowPlayingFormat\.time\(min\(safePosition, state\.duration\)\)/);
  assert.match(seek, /NowPlayingFormat\.time\(state\.duration\)/);
});

test('QF-LAYOUT footer label visibility is shared with platform reservations', () => {
  assert.match(footerMetrics, /static func showsLabels\(dynamicTypeIsAccessibilitySize: Bool, compactHeight: Bool\)/);
  assert.match(footer, /UnifiedFooterMetrics\.showsLabels\(/);
  assert.match(platformScreen, /let footerShowsLabels = UnifiedFooterMetrics\.showsLabels\(/);
  for (const view of [footer, platformScreen]) {
    assert.match(view, /UnifiedFooterMetrics\.showsLabels\(\s*dynamicTypeIsAccessibilitySize: dynamicTypeSize\.isAccessibilitySize,\s*compactHeight: verticalSizeClass == \.compact/);
  }
});

test('video drag and snap use the same content column on both sides of an iPad sidebar', () => {
  const engine = read('QuietFeed/Web/MediaPlaybackEngine.swift');
  assert.ok(engine.includes('leading: margin + (rightToLeft ? 0 : sidebar)'));
  assert.ok(engine.includes('trailing: margin + (rightToLeft ? sidebar : 0)'));
  assert.ok(platformScreen.includes('let midX = (window.insets.leading + bounds.width - window.insets.trailing) / 2'));
  assert.match(platformScreen, /landing\.x < midX\s*:\s*landing\.x > midX/);
});

test('QF-LAYOUT footer badges follow semantic layout direction', () => {
  const metrics = footerMetrics;
  assert.match(metrics, /static func badgeOffset\(rightToLeft: Bool\)/);
  assert.match(footer, /layoutDirection == \.rightToLeft \? \.topLeading : \.topTrailing/);
  assert.match(footer, /badgeOffset\(\s*rightToLeft: layoutDirection == \.rightToLeft/);
});

test('QF-ACCESS footer badges are announced as unread counts', () => {
  assert.match(footer, /accessibilityValue\(spokenBadgeValue\)/);
  assert.match(footer, /return badge > 99 \? "99 or more unread" : "\\\(badge\) unread"/);
});

test('expansion from Home or the mini-player requests focus once on the active provider', () => {
  const change = body(platformScreen, '.onChange(of: session.isMinimized)', '.onChange(of: scenePhase)');
  assert.match(change, /if !minimized \{[\s\S]*session\.platform\?\.id == platform\.id, scenePhase == \.active,\s*model\?\.isVideoFullscreen != true, !showSearch \{\s*closeFocusRequest &\+= 1/);
  assert.equal(platformScreen.split('closeFocusRequest &+= 1').length, 2);
  assert.equal(platformScreen.split('closeFocusRequest: closeFocusRequest').length, 3);
});

test('standard and immersive controls attach expansion focus to Close', () => {
  const primitives = read('QuietFeed/Theme/Primitives.swift');
  const modifier = body(primitives, 'struct ProviderCloseFocus:', 'struct WebTopBar:');
  assert.ok(modifier.includes('.accessibilityFocused($focused)'));
  assert.ok(modifier.includes('.onChange(of: request) { focused = true }'));
  assert.match(primitives, /crystalHeaderButton\("Close [^\n]*action: onClose\)\s*\.modifier\(ProviderCloseFocus\(request: closeFocusRequest\)\)/);
  const floating = body(platformScreen, 'private struct FloatingControls:', 'private func button(');
  assert.match(floating, /button\("xmark", label: "Close [\s\S]*\.modifier\(ProviderCloseFocus\(request: closeFocusRequest\)\)/);
});

test('QF-ACCESS restored music dock moves focus to recovered controls', () => {
  const method = body(platformScreen, 'private func adoptRestoredMusicDock()', '\n    private func expand()');
  const dock = body(platformScreen, 'private struct MusicDock: View', '\n/// Back for YouTube');
  assert.match(dock, /\.accessibilityLabel\("Music controls"\)\s*\.accessibilityFocused\(\$transportFocused\)/);
  assert.match(body(dock, 'private var playButton:', 'private var closeButton:'), /\.accessibilityFocused\(\$transportFocused\)/);
  assert.match(dock, /\.onAppear \{ transportFocused = true \}/);
  assert.doesNotMatch(method, /videoMiniFocused|closeFocusRequest/);
});

test('music restoration offers manual controls and an independent fallback for hung requests', () => {
  const controls = body(platformScreen, 'private func restoringMusicControls(', 'private func expireMusicRestore()');
  assert.match(controls, /Button\(action: expand\)/);
  assert.match(controls, /Button\(action: close\)/);
  assert.match(controls, /\.accessibilityAction\(named: "Close music player"\)/);
  assert.match(platformScreen, /restoringMusicControls\(width: window\.dock\.width\)\s*\.task\(id: restoreKey\) \{ await adoptRestoredMusicDock\(\) \}\s*\.task\(id: restoreKey\) \{ await expireMusicRestore\(\) \}/);
  const timeout = body(platformScreen, 'private func expireMusicRestore()', 'private func adoptRestoredMusicDock()');
  assert.match(timeout, /guard let key = restoreKey[\s\S]*Task\.sleep\(for: RestoredMusicDockPolicy\.foregroundTimeout\)[\s\S]*guard !Task\.isCancelled, restoreKey == key else \{ return \}\s*expand\(\)/);
  assert.doesNotMatch(timeout, /musicState\(|playerCommand\(/);
});

test('restored music rejects stale results before showing controls or expanding', () => {
  const key = body(platformScreen, 'private var restoreKey:', 'private func restoringMusicControls(');
  assert.match(key, /scenePhase == \.active, session\.isMinimized, dockState == nil,\s*session\.platform\?\.id == platform\.id/);
  assert.match(key, /owner: model\.map \{ ObjectIdentifier\(\$0\) \},\s*generation: session\.playbackSnapshot\.generation/);
  const method = body(platformScreen, 'private func adoptRestoredMusicDock()', '\n    private func expand()');
  assert.match(method, /!Task\.isCancelled && restoreKey == key/);
  assert.match(method, /await owner\.musicState\(\)\s*guard stillRestoring\(\), model === owner else \{ return \}\s*if let state \{\s*dockState = state/);
  assert.match(method, /if stillRestoring\(\), RestoredMusicDockPolicy\.shouldExpand/);
});

test('QF-237 session restoration resolves and persists the exact account before opening', () => {
  const method = body(browserSessions, 'private func restore(_ summary:', '\n}\n\nprivate struct ObsidianSessionCard');
  const resolveAt = method.indexOf('AccountSelection.restorationAccount(');
  const selectAt = method.indexOf('AccountSelection.select(');
  const saveAt = method.indexOf('try context.save()');
  const restoreAt = method.indexOf('session.restore(');
  assert.ok(resolveAt >= 0 && selectAt > resolveAt && saveAt > selectAt && restoreAt > saveAt);
  assert.match(method, /session\.closeCachedSession\(summary\.key\)/);
  assert.match(method.slice(restoreAt), /session\.restore\(platform, from: summary\)/);
});

test('QF-237 restoration account lookup requires both platform and data-store identity', () => {
  const method = body(models, 'static func restorationAccount(', '\n    static func select(');
  assert.match(method, /\$0\.platformID == key\.platformID/);
  assert.match(method, /\$0\.id == key\.dataStoreID/);
});

test('QF-237 same-platform nil-URL restoration can force a new visit', () => {
  const method = body(playerSession, 'func open(_ platform:', '\n    @discardableResult\n    func minimize');
  assert.match(method, /forceNewVisit:\s*Bool\s*=\s*false/);
  assert.match(method, /self\.platform\?\.id == platform\.id && url == nil && !forceNewVisit/);
});

test('QF-238 disabling restoration clears only restart metadata and reacts immediately', () => {
  const settingsAt = browserSessions.indexOf('struct BrowserSessionSettingsScreen:');
  assert.notEqual(settingsAt, -1);
  const settings = browserSessions.slice(settingsAt);
  assert.match(settings, /\.onChange\(of: restoresSessions\)/);
  assert.match(settings, /session\.restorationPreferenceDidChange\(enabled\)/);

  const method = body(playerSession, 'func restorationPreferenceDidChange(', '\n    func discardRecovery');
  assert.match(method, /restoredSessionSummaries\.removeAll\(\)/);
  assert.match(method, /refreshSessionSummaries\(persistRestoration: enabled\)/);
});

test('QF-238 cache refresh cannot rewrite restoration data after opt-out', () => {
  const method = body(playerSession, 'private func refreshSessionSummaries(', '\n    static func sanitizedRestorationURL');
  const preferenceAt = method.indexOf('BrowserSessionPreferences(defaults: defaults).restoresPreviousSessions');
  const removeAt = method.indexOf('defaults.removeObject(forKey: RecoveryKey.browserSessions)');
  const encodeAt = method.indexOf('JSONEncoder().encode');
  assert.ok(preferenceAt >= 0 && removeAt > preferenceAt && encodeAt > removeAt);
});

test('QF-238 persisted restoration URLs remove credentials, query and fragment', () => {
  const method = body(playerSession, 'static func sanitizedRestorationURL(', '\n    static func sanitizedRestorationTitle');
  assert.match(method, /components\.user = nil/);
  assert.match(method, /components\.password = nil/);
  assert.match(method, /components\.query = nil/);
  assert.match(method, /components\.fragment = nil/);
  assert.match(playerSession, /lastSafeURL: model\.containsSearch \? nil : Self\.sanitizedRestorationURL/);
});

test('QF-239 reducing the cache limit immediately enforces bounded WebView ownership', () => {
  const settingsAt = browserSessions.indexOf('struct BrowserSessionSettingsScreen:');
  assert.notEqual(settingsAt, -1);
  const settings = browserSessions.slice(settingsAt);
  assert.match(settings, /\.onChange\(of: maximumCachedSessions\)/);
  assert.match(settings, /session\.cacheLimitDidChange\(to: maximum\)/);

  const method = body(playerSession, 'func cacheLimitDidChange(', '\n    private func enforceCacheLimit');
  assert.match(method, /enforceCacheLimit\(maximumCachedSessions: maximumCachedSessions\)/);
  const enforcement = body(playerSession, 'private func enforceCacheLimit(', '\n    private func evict');
  assert.match(enforcement, /BrowserSessionPoolPolicy\(maximumCachedSessions:/);
  assert.match(enforcement, /while let candidate = policy\.evictionCandidate/);
  assert.match(enforcement, /evict\(candidate, refresh: false, preserveRestoration: true\)/);
});

test('QF-240 automatic eviction preserves a restorable card but explicit close does not', () => {
  const memoryWarning = body(playerSession, 'func handleMemoryWarning()', '\n    /// Whether `model`');
  assert.match(memoryWarning, /evict\(\$0, refresh: false, preserveRestoration: true\)/);
  const enforcement = body(playerSession, 'private func enforceCacheLimit(', '\n    private func evict');
  assert.match(enforcement, /evict\(candidate, refresh: false, preserveRestoration: true\)/);

  const eviction = body(playerSession, 'private func evict(', '\n    private func removeCachedSessions');
  assert.match(eviction, /restoredSessionSummaries\[key\] = keepsSummary \? cached\.summary : nil/);
  assert.match(eviction, /BrowserSessionPreferences\(defaults: defaults\)\.restoresPreviousSessions/);
  const explicitClose = body(playerSession, 'func closeCachedSession(', '\n    func closeInactiveSessions');
  assert.doesNotMatch(explicitClose, /preserveRestoration:\s*true/);
});

test('QF-240 restoring an evicted card consumes it before opening a fresh visit', () => {
  const screenRestore = body(browserSessions, 'private func restore(_ summary:', '\n}\n\nprivate struct ObsidianSessionCard');
  assert.match(screenRestore, /session\.restore\(platform, from: summary\)/);
  const restore = body(playerSession, 'func restore(_ platform: Platform, from summary:', '\n    @discardableResult\n    func minimize');
  const consumeAt = restore.indexOf('restoredSessionSummaries[summary.key] = nil');
  const refreshAt = restore.indexOf('refreshSessionSummaries()', consumeAt);
  const openAt = restore.indexOf('open(platform, at: summary.lastSafeURL', refreshAt);
  assert.ok(consumeAt >= 0 && refreshAt > consumeAt && openAt > refreshAt);
  assert.match(restore.slice(openAt), /forceNewVisit:\s*true/);
});

test('For You only uses active account history with both preferences enabled', () => {
  const picks = body(platformScreen, 'private struct YouTubeQueuePicks', 'private struct YouTubeLibraryResults:');
  assert.match(picks, /session.activeDataStoreID == owner/);
  assert.match(picks, /\$0.id == owner && \$0.platformID == "youtube" && \$0.isActive/);
  assert.match(picks, /\$0.platformID == "youtube" && \$0.accountID == account/);
  assert.match(picks, /history: remember && rememberYouTube \? Array\(history.prefix\(40\)\) : \[\]/);
  assert.match(picks, /LocalSearch.queuePicks\(cards: cards, queue: queue, library: library, pinned: pins\)/);
  assert.doesNotMatch(picks, /URLSession|callAsyncJavaScript|providerSuggestions|\.open\(/);
});

test('watch controls bind edits to the inspected player and retry only inspection', () => {
  const panel = body(platformScreen, 'private struct YouTubeWatchControls:', 'enum NowPlayingFormat');
  assert.match(panel, /Slider\(value: \$target, in: info.lower\.\.\.info.upper, step: 1\)/);
  assert.match(panel, /Request\(action: \.seek, value: target, token: info.token\)/);
  assert.match(panel, /Request\(action: \.speed, value: rate, token: info.token\)/);
  assert.match(panel, /request.id == job.id && finished != job.id/);
  assert.match(panel, /session.playbackSnapshot.generation == generation/);
  assert.match(panel, /model.currentURL == page && model.activeTab == nil/);
  assert.match(panel, /Task.sleep\(for: .seconds\(4\)\)/);
  const retries = panel.slice(panel.indexOf('for delay in'));
  assert.match(retries, /guard current\(\) else \{ return \}\s+json = await model.playerAction\(\.inspect, token: job.bookmarkKey == nil \? "" : job.token\)/);
  assert.doesNotMatch(retries, /playerAction\(job.action/);
});

test('bookmark saves revalidate the page, active account and fresh player time', () => {
  const panel = body(platformScreen, 'private struct YouTubeWatchControls:', 'enum NowPlayingFormat');
  assert.match(panel, /session.activeDataStoreID == id/);
  assert.match(panel, /model.webView\?\.url == page/);
  assert.match(panel, /guard let owner, videoKey == key, phase == .active/);
  assert.match(panel, /owner\?\.id == accountID[^]*updateMoment\(Int\(snapshot.position\), key: key, saved: true\)/);
  assert.match(panel, /try context.save\(\)[^]*owner.youtubeMomentsData = previous/);
  assert.match(panel, /Request\(action: .seek, value: time, token: info.token\)/);
});

test('My Moments keeps edits and resume actions inside the active YouTube account', () => {
  const library = read('QuietFeed/Screens/UniversalLibraryScreen.swift');
  const screen = body(library, 'private struct MyMomentsScreen:', 'private struct LibraryQuickCard:');
  assert.match(screen, /MomentList\(owner: owner\).id\(owner.id\)/);
  assert.match(screen, /remember && rememberYouTube/);
  assert.match(screen, /row.accountID == owner.id/);
  assert.match(screen, /owner.isActive && owner.platformID == "youtube"/);
  assert.match(screen, /guard current\(mark\) else[^]*try context.save\(\)[^]*owner.youtubeMomentsData = previous/);
  assert.match(screen, /guard current\(mark\), let platform[^]*link.canonicalKey == mark.key[^]*connectivity.isOnline[^]*focus.blocksPlatforms[^]*resumePosition: Double\(mark.second\), resumeShouldPlay: true/);
  assert.doesNotMatch(screen, /URLSession|callAsyncJavaScript|providerSuggestions/);
});

test('Creators validates page ownership, isolates pins and only navigates on open', () => {
  const panel = body(platformScreen, 'private struct YouTubeCreatorsPanel:', 'private struct YouTubeQueuePicks');
  const reader = body(webModel, 'func youtubeCreators()', 'func youtubeQueueCards()');
  assert.match(reader, /contentWorld: .defaultClient[^]*webView.url == page[^]*creator.url\(\) != nil/);
  assert.match(panel, /model.dataStoreID == owner, session.activeDataStoreID == owner/);
  assert.match(panel, /await model.youtubeCreators\(\)[^]*request == id, account != nil[^]*generation == generation/);
  const toggle = body(panel, 'private func toggle(', 'private func open(');
  assert.match(toggle, /try account.setPinnedCreator[^]*try context.save\(\)[^]*account.pinnedCreatorsData = previous/);
  assert.doesNotMatch(toggle,/model.open|callAsyncJavaScript/);
  assert.match(panel,/connectivity.isOnline[^]*focus.blocksPlatforms[^]*model.open\(url\)/);
});

test('YouTube result filtering uses the active results document and queues without opening another page',()=>{
  const reader=body(webModel,'func youtubeSearchResults(', 'func youtubeCreators(');
  assert.match(reader,/youtubeResultsPage == page[^]*contentWorld: .defaultClient[^]*!Task.isCancelled, youtubeResultsPage == page, webView.url == page/);
  assert.match(reader,/row.url != nil, includeShorts \|\| row.kind != .short/);
  const panel=read('QuietFeed/Screens/YouTubeResultBrowser.swift');
  assert.match(panel,/model.dataStoreID == owner && session.activeDataStoreID == owner/);
  assert.match(panel,/await model.youtubeSearchResults[^]*request == id, current, session.playbackSnapshot.generation == generation/);
  assert.match(panel,/connectivity.isOnline[^]*focus.blocksPlatforms[^]*model.open\(url\)/);
  assert.match(panel,/!queue.contains[^]*queue.append/);
  assert.doesNotMatch(panel.slice(panel.indexOf('queue.append')), /model.open|trackSearchLaunch/);
});

test('saved playlists verify account ownership, require queue replacement consent and restore failed writes',()=>{
  const view=read('QuietFeed/Screens/YouTubePlaylists.swift');
  assert.match(view,/session.activeDataStoreID == owner[^]*!session.cleanupPlatformIDs.contains\("youtube"\)/);
  assert.match(view,/try account.youtubePlaylists\(\)[^]*try context.save\(\)[^]*account.youtubePlaylistsData = previous/);
  assert.match(view,/if queue.isEmpty \{ play\(cards\) \} else \{ pending = cards \}/);
  assert.match(view,/Button\("Replace and play"\) \{ play\(cards\) \}/);
  assert.match(view,/connectivity.isOnline[^]*focus.blocksPlatforms[^]*start\(cards, repeatPlaylist\)/);
  assert.match(view,/WebModel.QueueCard.validID\(id\)[^]*https:\/\/m.youtube.com\/watch/);
  assert.match(platformScreen,/queueRepeat = .off\s+pendingNext = nil/);
});

test('comment jumps validate the active player before applying a timestamp',()=>{
  const panel=read('QuietFeed/Screens/YouTubeDiscussion.swift');
  const reader=body(webModel,'func youtubeDiscussion(', 'var youtubeResultsPage:');
  assert.match(reader,/currentURL == page && webView.url == page[^]*contentWorld: .defaultClient[^]*guard current\(\)/);
  assert.match(panel,/session.activeDataStoreID == owner && model.dataStoreID == owner/);
  assert.match(panel,/await model.playerAction\(.inspect\)[^]*valid\(\), canInteract[^]*await model.playerAction\(.seek, value: Double\(second\), token: inspection.token\)/);
  assert.doesNotMatch(panel,/UserDefaults|URLSession|modelContext|UIPasteboard/);
});

test('queued fullscreen handoff requires its own committed navigation and active playback',()=>{
  const restore=body(webModel,'func restoreQueueFullscreen(', 'func replayEndedYouTubeVideo(');
  assert.match(restore,/cancelQueueFullscreen\(\)[^]*request.committed[^]*request.deadline > Date.now[^]*webView.url == page[^]*!isPictureInPictureActive[^]*await webView.callAsyncJavaScript/);
  assert.match(webModel,/request.navigation === navigation, request.page == webView.url[^]*queueNavigation\?\.committed = true/);
  assert.match(webModel,/status == "playing", playbackWasPlaying[^]*queuedFullscreenPage = request.page/);
  assert.match(platformScreen,/guard allowsQueuePresentation else [^]*await model.restoreQueueFullscreen\(page\)/);
  assert.match(body(webModel,'func pauseForListeningBreak()', 'func park('), /cancelQueueFullscreen\(\)/);
});
