/* D-Tabs – © 2026 Ozan Nurettin Süel, Apache-2.0 */
'use strict';
const $ = s => document.querySelector(s);

/* follow the system's light or dark setting */
const dark = matchMedia('(prefers-color-scheme: dark)');
const applyTheme = () => document.documentElement.setAttribute('data-bs-theme', dark.matches ? 'dark' : 'light');
applyTheme();
dark.addEventListener('change', applyTheme);

$('#language').addEventListener('change', () => $('#language-form').submit());

/* ask before deleting; runs before htmx sees the event */
document.addEventListener('submit', e => {
  const question = e.target.dataset.confirm;
  if (question && !confirm(question)) { e.preventDefault(); e.stopPropagation(); }
}, true);

/* show the newest notes */
const scrollDown = () => { const s = $('#sheet #staff'); if (s) s.scrollTop = s.scrollHeight; };
scrollDown();
document.addEventListener('htmx:afterSwap', e => {
  if (e.detail.target.id === 'dialog-body') {
    if (!$('#dialog').open) $('#dialog').showModal();
    $('#dialog').scrollTop = 0; // focus on the close button scrolls down
  }
  if (e.detail.target.id === 'sheet') scrollDown();
});

const offline = on => { $('#offline').hidden = !on; };
document.addEventListener('htmx:sendError', () => offline(true));
document.addEventListener('htmx:responseError', () => offline(true));
document.addEventListener('htmx:afterOnLoad', () => offline(false));
