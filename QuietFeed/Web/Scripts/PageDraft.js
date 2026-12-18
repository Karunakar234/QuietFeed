// A single-line composer may retain search attributes after the provider reuses it.
// Match explicit message semantics before reading any single-line field value.
function messageInput(el) {
  if (el.type !== 'text' && el.type !== 'search') return false;
  const action = /^(?:(write|send|add|type|enter|compose|start)\s+(?:(?:a|an|your)\s+)?)?(?:message|reply|comment)\b/i;
  // A search field may be labeled "Message search". Require a composer
  // prompt or an exact label before overriding explicit search semantics.
  const composer = label => {
    const match = action.exec(label);
    return !!match && (el.type === 'text' || !!match[1] || match[0] === label);
  };
  const ids = el.getAttribute('aria-labelledby')?.trim();
  if (ids && composer(ids.split(/\s+/).map(id => document.getElementById(id)?.textContent || '').join(' ').trim())) return true;
  return composer((el.getAttribute('aria-label') || '').trim()) ||
    composer(el.placeholder.trim()) || (el.type === 'text' && /^(message|reply|comment)$/i.test(el.name));
}

// Leaving the page discards a half-written post, reply or message on these sites.
const unsentDraft = (emptyPrompt = null, additionalMessageInput = null) => Array.from(document.querySelectorAll(
  'input:not([type]),input[type="text"],input[type="search"],textarea,[contenteditable]:not([contenteditable="false"]),[role="textbox"]:not(input)'
)).some(el => {
  if (el === emptyPrompt) return false;
  if (el.matches('input') && !messageInput(el) && !additionalMessageInput?.(el)) return false;
  if (el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[aria-readonly="true"]') ||
      el.disabled || el.readOnly) return false;
  const text=(el.matches('textarea,input') ? el.value : el.textContent) || '';
  if (!text.replace(/[\s\u200b-\u200d\ufeff]/g,'')) return false;
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  return rect.width>0 && rect.height>0 && style.visibility==='visible' && style.display!=='none';
});
