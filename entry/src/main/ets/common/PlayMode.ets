export const PLAY_MODE_OFF: string = 'off';
export const PLAY_MODE_SINGLE: string = 'single';
export const PLAY_MODE_LIST: string = 'list';
export const PLAY_MODE_SHUFFLE: string = 'shuffle';
export const PLAY_MODES: string[] = [PLAY_MODE_OFF, PLAY_MODE_SINGLE, PLAY_MODE_LIST, PLAY_MODE_SHUFFLE];

interface TrackStat {
  seen: boolean;
  lastIndex: number;
}

let playIndex: number = 0;
let stats: Record<string, TrackStat> = {};

export function resetPlayHistory(): void {
  stats = {};
  playIndex = 0;
}

export function markTrackPlayed(path: string): void {
  const old = stats[path];
  const st: TrackStat = old === undefined ? { seen: true, lastIndex: playIndex } : { seen: true, lastIndex: playIndex };
  stats[path] = st;
  playIndex++;
}

export function trackWeight(path: string): number {
  const st = stats[path];
  if (st === undefined || !st.seen) {
    return 1;
  }
  const n = Math.max(0, playIndex - 1 - st.lastIndex);
  return 1.001 - Math.pow(0.9, n);
}

export function pickShuffle(paths: string[]): string {
  if (paths.length === 0) {
    return '';
  }
  let total = 0;
  for (const p of paths) {
    total += trackWeight(p);
  }
  let r = Math.random() * total;
  for (const p of paths) {
    r -= trackWeight(p);
    if (r <= 0) {
      return p;
    }
  }
  return paths[paths.length - 1];
}

export function modeLabelKey(mode: string): string {
  if (mode === PLAY_MODE_SINGLE) {
    return 'mode_single';
  }
  if (mode === PLAY_MODE_LIST) {
    return 'mode_list';
  }
  if (mode === PLAY_MODE_SHUFFLE) {
    return 'mode_shuffle';
  }
  return 'mode_off';
}
