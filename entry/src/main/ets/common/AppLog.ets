export class AppLog {
  private static inst: AppLog = new AppLog();

  static instance(): AppLog {
    return AppLog.inst;
  }

  lines: string[] = [];

  add(tag: string, msg: string): void {
    const d = new Date();
    const hh = d.getHours().toString().padStart(2, '0');
    const mm = d.getMinutes().toString().padStart(2, '0');
    const ss = d.getSeconds().toString().padStart(2, '0');
    this.lines.push(`[${hh}:${mm}:${ss}] ${tag} ${msg}`);
    if (this.lines.length > 500) {
      this.lines = this.lines.slice(this.lines.length - 500);
    }
  }

  clear(): void {
    this.lines = [];
  }
}
