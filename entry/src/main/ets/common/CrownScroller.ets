import { AppLog } from './AppLog';

const FRICTION: number = 0.92;
const MIN_VELOCITY: number = 0.8;
const FRAME_MS: number = 16;

export class CrownScroller {
  private scroller: Scroller;
  private velocity: number = 0;
  private lastTime: number = 0;
  private timer: number = -1;

  constructor(scroller: Scroller) {
    this.scroller = scroller;
  }

  handle(e: CrownEvent): void {
    const now = Date.now();
    const dt = this.lastTime === 0 ? FRAME_MS : Math.max(8, now - this.lastTime);
    this.lastTime = now;
    const px = -e.degree * 3;
    this.velocity = px * FRAME_MS / dt;
    try {
      this.scroller.scrollBy(0, px);
    } catch (err) {
    }
    AppLog.instance().add('CROWN', `a=${e.action} d=${e.degree} v=${Math.round(this.velocity)}`);
    if (e.action === CrownAction.END) {
      this.fling();
    }
  }

  fling(): void {
    this.stopFling();
    if (Math.abs(this.velocity) < 2) {
      return;
    }
    this.timer = setInterval(() => {
      this.velocity = this.velocity * FRICTION;
      if (Math.abs(this.velocity) < MIN_VELOCITY) {
        this.stopFling();
        return;
      }
      try {
        this.scroller.scrollBy(0, this.velocity);
      } catch (err) {
        this.stopFling();
      }
    }, FRAME_MS);
  }

  stopFling(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }
}
