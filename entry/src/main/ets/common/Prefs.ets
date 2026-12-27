import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { i18n } from '@kit.LocalizationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { normalizeLang, setCurrentLang } from './I18n';

const STORE_NAME: string = 'mbcdocs_prefs';
const KEY_LANG: string = 'lang_override';
const KEY_PRIVACY: string = 'privacy_agreed';
const KEY_EQ_CONFIG: string = 'eq_config';
const KEY_DSP_BUFFER: string = 'dsp_buffer';
const KEY_PLAY_MODE: string = 'play_mode';
const DSP_BUFFERS: number[] = [32, 64, 128, 256, 512, 1024, 2048, 4096];

let store: preferences.Preferences | null = null;

export function initPrefs(context: common.Context): void {
  try {
    const options: preferences.Options = { name: STORE_NAME };
    store = preferences.getPreferencesSync(context, options);
  } catch (e) {
    store = null;
  }
}

function flushStore(): void {
  if (store === null) {
    return;
  }
  try {
    store.flush((err: BusinessError) => {
      if (err) {
        return;
      }
    });
  } catch (e) {
  }
}

export function prefGetString(key: string, def: string): string {
  if (store === null) {
    return def;
  }
  try {
    const v = store.getSync(key, def);
    if (typeof v === 'string') {
      return v;
    }
    return def;
  } catch (e) {
    return def;
  }
}

export function prefPutString(key: string, value: string): void {
  if (store === null) {
    return;
  }
  try {
    store.putSync(key, value);
    flushStore();
  } catch (e) {
  }
}

export function prefGetBool(key: string, def: boolean): boolean {
  if (store === null) {
    return def;
  }
  try {
    const v = store.getSync(key, def);
    if (typeof v === 'boolean') {
      return v;
    }
    return def;
  } catch (e) {
    return def;
  }
}

export function prefPutBool(key: string, value: boolean): void {
  if (store === null) {
    return;
  }
  try {
    store.putSync(key, value);
    flushStore();
  } catch (e) {
  }
}

function systemLang(): string {
  try {
    return normalizeLang(i18n.System.getSystemLanguage());
  } catch (e) {
    return 'zh';
  }
}

export function getLangOverride(): string {
  const v = prefGetString(KEY_LANG, '');
  if (v === 'zh' || v === 'en') {
    return v;
  }
  return '';
}

export function initLanguage(): string {
  const override = getLangOverride();
  const lang = override === '' ? systemLang() : override;
  setCurrentLang(lang);
  AppStorage.setOrCreate('mbcdocsLang', lang);
  return lang;
}

export function changeLanguage(override: string): void {
  let ov = '';
  if (override === 'zh' || override === 'en') {
    ov = override;
  }
  prefPutString(KEY_LANG, ov);
  const lang = ov === '' ? systemLang() : ov;
  setCurrentLang(lang);
  AppStorage.setOrCreate('mbcdocsLang', lang);
}

export function onSystemLanguageChange(sysLang: string): void {
  if (getLangOverride() !== '') {
    return;
  }
  const lang = normalizeLang(sysLang);
  setCurrentLang(lang);
  AppStorage.setOrCreate('mbcdocsLang', lang);
}

export function isPrivacyAgreed(): boolean {
  return prefGetBool(KEY_PRIVACY, false);
}

export function setPrivacyAgreed(): void {
  prefPutBool(KEY_PRIVACY, true);
}

export function clearPrivacyAgreed(): void {
  prefPutBool(KEY_PRIVACY, false);
}

export function getEqConfig(): string {
  return prefGetString(KEY_EQ_CONFIG, '');
}

export function setEqConfig(raw: string): void {
  prefPutString(KEY_EQ_CONFIG, raw);
}

export function getDspBufferSize(): number {
  const raw = prefGetString(KEY_DSP_BUFFER, '256');
  const n = Number(raw);
  for (const v of DSP_BUFFERS) {
    if (v === n) {
      return n;
    }
  }
  return 256;
}

export function setDspBufferSize(size: number): void {
  prefPutString(KEY_DSP_BUFFER, `${size}`);
}

export function getPlayMode(): string {
  const v = prefGetString(KEY_PLAY_MODE, 'off');
  if (v === 'single' || v === 'list' || v === 'shuffle') {
    return v;
  }
  return 'off';
}

export function setPlayMode(mode: string): void {
  prefPutString(KEY_PLAY_MODE, mode);
}
