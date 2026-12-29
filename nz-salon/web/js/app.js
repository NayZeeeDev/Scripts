// Start: keyboard, then ask the game for its settings.
window.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape' || !Panel.onclose) return;
  e.preventDefault();
  Panel.onclose();
});
Nui.start().then(() => { if (!Nui.inGame) Mock.start(); });
