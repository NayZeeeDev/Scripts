import React from 'react';
import ReactDOM from 'react-dom/client';
import '@fontsource/barlow-condensed/latin-500.css';
import '@fontsource/barlow-condensed/latin-600.css';
import '@fontsource/barlow-condensed/latin-700.css';
import '@fontsource/barlow-condensed/latin-700-italic.css';
import '@fontsource/barlow/latin-400.css';
import '@fontsource/barlow/latin-500.css';
import '@fontsource/barlow/latin-600.css';
import '@fontsource/jetbrains-mono/latin-400.css';
import '@fontsource/jetbrains-mono/latin-500.css';
import './index.css';
import './skin.css';
import App from './App';
import { IS_MOCK, post, type NuiMessage } from './lib/nui';
import { useStore } from './lib/store';
import type { UiConfig } from './lib/types';

// Queue Lua messages until the `ready` reply (UiConfig) has been applied.
const queue: NuiMessage[] = [];
let live = false;
let dead = false;

window.addEventListener('message', (e: MessageEvent) => {
  const msg = e.data as NuiMessage;
  if (!msg || typeof msg.action !== 'string') return;
  if (dead) return;
  if (!live) { queue.push(msg); return; }
  useStore.getState().onMessage(msg.action, msg.data);
});

async function boot() {
  if (IS_MOCK) {
    const m = await import('./dev/mock');
    m.installMock();
  }
  let cfg: UiConfig | null = null;
  for (let i = 0; i < 30 && !cfg; i++) {
    const r = await post<UiConfig>('ready', {});
    if (r && typeof r === 'object' && Array.isArray((r as UiConfig).themes)) cfg = r as UiConfig;
    else await new Promise((res) => setTimeout(res, 1000));
  }
  if (!cfg) {
    // Lua never answered with a config: never leave the boot veil over the game, and stop buffering messages
    useStore.setState({ veil: { on: false, ms: 0 } });
    queue.length = 0;
    dead = true;
    return;
  }
  useStore.getState().boot(cfg);
  live = true;
  while (queue.length) {
    const m = queue.shift()!;
    useStore.getState().onMessage(m.action, m.data);
  }
  if (IS_MOCK) (await import('./dev/mock')).afterBoot();
}

/** A render error must never leave a blank screen holding NUI focus: log it, close the admin panel if it was
 *  the cause, and mount the app again on the next frame. */
class Guard extends React.Component<{ children: React.ReactNode }, { n: number; err: boolean }> {
  state = { n: 0, err: false };
  static getDerivedStateFromError() { return { err: true }; }
  componentDidCatch(e: unknown) {
    console.error('[nayzeee-multicharacter] UI error', e);
    if (useStore.getState().admin) { useStore.setState({ admin: false }); post('adminClose'); }
    if (this.state.n < 5) requestAnimationFrame(() => this.setState((s) => ({ n: s.n + 1, err: false })));
  }
  render() { return this.state.err ? null : <React.Fragment key={this.state.n}>{this.props.children}</React.Fragment>; }
}

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <Guard><App /></Guard>
  </React.StrictMode>,
);
boot();
