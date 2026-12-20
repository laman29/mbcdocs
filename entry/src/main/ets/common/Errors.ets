import { promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppLog } from './AppLog';
import { getCurrentLang, tr } from './I18n';

export function errText(e: Object): string {
  const be = e as BusinessError;
  if (be && be.message !== undefined) {
    return `${be.code ?? ''} ${be.message}`;
  }
  return String(e);
}

export function logLine(tag: string, msg: string): void {
  try {
    AppLog.instance().add(tag, msg);
  } catch (e) {
  }
}

export function popError(context: Context | undefined, e: Object): void {
  const msg = errText(e);
  logLine('ERROR', msg);
  const lang = getCurrentLang();
  try {
    promptAction.showDialog({
      title: tr(lang, 'error_title'),
      message: msg.length > 160 ? msg.substring(0, 160) + '…' : msg,
      buttons: [{ text: tr(lang, 'got_it'), color: '#000000' }]
    });
  } catch (err) {
    console.error(`popError failed: ${String(err)}`);
  }
}

export function popInfo(title: string, message: string): void {
  logLine('INFO', `${title}: ${message}`);
  const lang = getCurrentLang();
  try {
    promptAction.showDialog({
      title: title,
      message: message,
      buttons: [{ text: tr(lang, 'got_it'), color: '#000000' }]
    });
  } catch (err) {
    console.error(`popInfo failed: ${String(err)}`);
  }
}
