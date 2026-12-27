let gDspStarted: boolean = false;

export function isDspStarted(): boolean {
  return gDspStarted;
}

export function setDspStarted(): void {
  gDspStarted = true;
}

export function clearDspStarted(): void {
  gDspStarted = false;
}
