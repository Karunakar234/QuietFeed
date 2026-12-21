// Build-free source guards for native async ownership boundaries.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const read = name => fs.readFileSync(path.resolve(__dirname, '../..', name), 'utf8');
const webModel = read('QuietFeed/Web/WebModel.swift');
const platformScreen = read('QuietFeed/Screens/PlatformScreen.swift');

function body(source, anchor, nextAnchor) {
  const start = source.indexOf(anchor);
  assert.notEqual(start, -1, anchor);
  const end = source.indexOf(nextAnchor, start + anchor.length);
  assert.notEqual(end, -1, nextAnchor);
  return source.slice(start, end);
}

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
