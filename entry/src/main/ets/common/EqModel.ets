import { getEqConfig, setEqConfig } from './Prefs';

export interface EqFilter {
  id: number;
  type: string;
  freq: number;
  gain: number;
  q: number;
  enabled: boolean;
}

export interface EqConfig {
  enabled: boolean;
  filters: EqFilter[];
}

export const EQ_FILTER_TYPES: string[] = [
  'peaking', 'allpass', 'lowshelf', 'highshelf', 'highpass', 'lowpass', 'notch', 'bandpass'
];

export function defaultEqConfig(): EqConfig {
  const cfg: EqConfig = { enabled: true, filters: [] };
  return cfg;
}

export function normalizeEqConfig(raw: string): EqConfig {
  const cfg = defaultEqConfig();
  if (raw === '') {
    return cfg;
  }
  try {
    const obj = JSON.parse(raw) as EqConfig;
    if (obj === undefined || obj === null) {
      return cfg;
    }
    if (typeof obj.enabled === 'boolean') {
      cfg.enabled = obj.enabled;
    }
    if (Array.isArray(obj.filters)) {
      const list: EqFilter[] = [];
      for (const item of obj.filters) {
        if (item === undefined || item === null) {
          continue;
        }
        const f: EqFilter = {
          id: typeof item.id === 'number' ? item.id : list.length + 1,
          type: typeof item.type === 'string' && EQ_FILTER_TYPES.indexOf(item.type) >= 0 ? item.type : 'peaking',
          freq: typeof item.freq === 'number' && item.freq > 0 ? item.freq : 1000,
          gain: typeof item.gain === 'number' ? item.gain : 0,
          q: typeof item.q === 'number' && item.q > 0 ? item.q : 1,
          enabled: typeof item.enabled === 'boolean' ? item.enabled : true
        };
        list.push(f);
      }
      cfg.filters = list;
    }
  } catch (e) {
  }
  return cfg;
}

export function loadEqConfig(): EqConfig {
  return normalizeEqConfig(getEqConfig());
}

export function saveEqConfig(cfg: EqConfig): void {
  setEqConfig(JSON.stringify(cfg));
}

export function eqTypeLabelKey(type: string): string {
  return 'eq_type_' + type;
}
