// One bounded resume attempt. A delayed play promise must still belong to the
// same page, source and sole eligible player before reporting a result.
const eligiblePlayers = () => Array.from(document.querySelectorAll('video, audio')).filter(media =>
    media.isConnected && media.currentSrc && !media.ended && !media.error &&
    !media.muted && media.volume > 0 && !media.loop &&
    !media.closest('[hidden],[inert],[aria-hidden="true"],.ad-showing,.ad-interrupting,[data-preview="true"],[data-testid="preview"]'));
const candidates = eligiblePlayers();
if (candidates.length !== 1) return 'unavailable';
const media = candidates[0];
if (!media.paused) return 'playing';
const source = media.currentSrc;
const page = location.href;
let rejected = false;
try { await media.play(); } catch { rejected = true; }
const current = eligiblePlayers();
if (location.href !== page || media.currentSrc !== source ||
    current.length !== 1 || current[0] !== media) return 'superseded';
return rejected || media.paused ? 'rejected' : 'playing';
