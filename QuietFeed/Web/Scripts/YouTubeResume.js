// One attempt on the requested watch page. Native code owns the retry budget.
if (location.href !== expectedPage || location.pathname !== '/watch' ||
    !['m.youtube.com', 'www.youtube.com', 'youtube.com'].includes(location.hostname) ||
    document.hidden || document.pictureInPictureElement || navigator.userActivation?.hasBeenActive ||
    !Number.isFinite(position) || position < 0) return 'stop';
const players = Array.from(document.querySelectorAll('#movie_player video, #player video, ytm-player video'))
  .filter(v => v.isConnected && !v.closest('[hidden],[inert],[aria-hidden="true"],[data-preview="true"],[data-testid="preview"]') &&
    v.getClientRects().length && getComputedStyle(v).visibility === 'visible');
if (!players.length) return 'waiting';
if (players.length !== 1) return 'stop';
const video = players[0];
if (video.closest('.ad-showing,.ad-interrupting')) return 'waiting';
if (video.error || video.ended || video.loop || video.closest('.ytp-live')) return 'stop';
if (!video.currentSrc || video.readyState < 1 || !video.duration) return 'waiting';
if (!Number.isFinite(video.duration) || position >= video.duration) return 'stop';
if (video.seeking) return 'waiting';
try {
  video.currentTime = position;
  if (shouldPlay && video.paused) video.play().catch(() => {});
  else if (!shouldPlay && !video.paused) video.pause();
  return 'applied';
} catch { return 'stop'; }
