import { create } from 'zustand';
import type { Vec } from './api';

export const TABS = ['dashboard', 'players', 'characters', 'slots', 'codes', 'beds', 'seasons', 'tools'] as const;
export type AdminTab = typeof TABS[number];

/** What the bed editor opens on (an existing entry or a new model) */
export interface EditTarget { model: string; label?: string; offset?: Vec | null; heading?: number | null; source?: 'config' | 'custom'; isNew?: boolean; /** bumps on every open so re-opening the same model restarts the preview */ seq?: number }

/** Panel UI state (tab, open bed editor). Dev previews deep-link through it. */
export const useAdminUi = create<{ tab: AdminTab; editor: EditTarget | null; reload: number }>(() => ({ tab: 'dashboard', editor: null, reload: 0 }));
