import { promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppLog } from './AppLog';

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
  try {
    promptAction.showDialog({
      title: '出错',
      message: msg.length > 160 ? msg.substring(0, 160) + '…' : msg,
      buttons: [{ text: '知道了', color: '#000000' }]
    });
  } catch (err) {
    console.error(`popError failed: ${String(err)}`);
  }
}

export function popInfo(title: string, message: string): void {
  logLine('INFO', `${title}: ${message}`);
  try {
    promptAction.showDialog({
      title: title,
      message: message,
      buttons: [{ text: '知道了', color: '#000000' }]
    });
  } catch (err) {
    console.error(`popInfo failed: ${String(err)}`);
  }
}
