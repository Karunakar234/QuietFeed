// Collapses YouTube's playlist panel when a playlist (or Mix) opens with it expanded over the landscape
// watch page's player. It presses YouTube's own "Hide playlist videos" button, as a person would, once.
// A callAsyncJavaScript body; returns whether the button was pressed.
const page = location.href;
const deadline = Date.now() + 4000;
while (Date.now() < deadline) {
  if (location.pathname !== '/watch' || location.href !== page) return false;
  const hide = document.querySelector('button[aria-label="Hide playlist videos" i]');
  if (hide) { hide.click(); return true; }
  // Already collapsed: leave the person's choice alone.
  if (document.querySelector('button[aria-label="Show playlist videos" i]')) return false;
  await new Promise((resolve) => setTimeout(resolve, 250));
}
return false;
