// One bounded resume attempt. A delayed play promise must still belong to the
// same page, source and sole eligible player before reporting a result.
const eligiblePlayers = () => Array.from(document.querySelectorAll('video, audio')).filter(media =>
    media.isConnected && media.currentSrc && !media.ended && !media.error &&
    !media.muted && media.volume > 0 && !media.loop &&
    !media.closest('[hidden],[inert],[aria-hidden="true"],.ad-showing,.ad-interrupting,[data-preview="true"],[data-testid="preview"]'));
const candidates = eligiblePlayers();
if (candidates.length !== 1) return attempt === 0 ? 'unavailable' : 'superseded';
const media = candidates[0];
const source = media.currentSrc;
const page = location.href;
// A provider may swap the element or track between native retries without changing URL.
// Keep one transient marker on the element, never in DOM attributes or persistent storage.
const marker = Symbol.for('quietfeed.interruptionResume');
const previous = media[marker];
if (attempt > 0 && (previous?.id !== recoveryID || previous.source !== source ||
    previous.page !== page || previous.next !== attempt)) return 'superseded';
delete media[marker];
if (!media.paused) return 'playing';
const owner = {id: recoveryID, source, page};
media[marker] = owner;
// A pending play() is still owned by the provider. Stop waiting without issuing
// another command, even if the original promise eventually rejects.
let timer;
let outcome;
try {
    outcome = await Promise.race([
        Promise.resolve(media.play()).then(() => 'resolved'),
        new Promise(resolve => { timer = setTimeout(() => resolve('timedOut'), 4000); })
    ]);
} catch {
    outcome = 'rejected';
} finally {
    clearTimeout(timer);
}
if (media[marker] !== owner) return 'superseded';
delete media[marker];
const current = eligiblePlayers();
if (location.href !== page || media.currentSrc !== source ||
    current.length !== 1 || current[0] !== media) return 'superseded';
// A buffering player may already have cleared paused. Let its own events
// report progress instead of publishing a false failure or success.
if (outcome === 'timedOut') return media.paused ? 'timedOut' : 'pending';
if (outcome === 'resolved' && !media.paused) return 'playing';
if (hasRetry) media[marker] = {...owner, next: attempt + 1};
return 'rejected';
