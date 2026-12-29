// The contract with the game. Messages come in as { action, data }; requests go
// out as POST callbacks with a JSON body. Nothing else in the page talks to the game.
const Nui = (() => {
  const inGame = typeof GetParentResourceName === 'function';
  const handlers = {};
  let cfg = {};

  window.addEventListener('message', (event) => {
    const { action, data } = event.data || {};
    if (handlers[action]) handlers[action](data);
  });

  /** POST a callback and return its JSON answer. Never throws: failures come back as { err }. */
  async function post(name, data = {}) {
    if (!inGame) return Mock.answer(name, data);
    try {
      const reply = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) });
      return await reply.json();
    } catch {
      return { err: 'The game did not answer. Try again.' };
    }
  }

  return {
    inGame,
    get cfg() { return cfg; },
    /** Register the handler for a message from the game. */
    on(action, fn) { handlers[action] = fn; },
    post,
    /** A server request passed straight through. Resolves to { res, err }. */
    rpc: (name, data = {}) => post('rpc', { name, data }),
    async start() { const c = await post('ready'); if (c && c.cuts) cfg = c; },
  };
})();
