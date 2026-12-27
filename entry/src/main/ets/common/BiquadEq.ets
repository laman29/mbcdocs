import { EqFilter } from './EqModel';

export interface EqBiquadCoeffs {
  b0: number;
  b1: number;
  b2: number;
  a1: number;
  a2: number;
}

export function designBiquad(type: string, freq: number, gain: number, q: number, sampleRate: number): EqBiquadCoeffs {
  let sr = sampleRate;
  if (sr <= 0) {
    sr = 48000;
  }
  let f = freq;
  if (f < 1) {
    f = 1;
  }
  if (f > sr * 0.49) {
    f = sr * 0.49;
  }
  let qq = q;
  if (qq < 0.05) {
    qq = 0.05;
  }
  const w0 = 2 * Math.PI * f / sr;
  const cs = Math.cos(w0);
  const sn = Math.sin(w0);
  const alpha = sn / (2 * qq);
  const A = Math.pow(10, gain / 40);
  const sqrtA = Math.sqrt(A);
  let b0 = 1;
  let b1 = 0;
  let b2 = 0;
  let a0 = 1;
  let a1 = 0;
  let a2 = 0;
  if (type === 'lowpass') {
    b0 = (1 - cs) / 2;
    b1 = 1 - cs;
    b2 = (1 - cs) / 2;
    a0 = 1 + alpha;
    a1 = -2 * cs;
    a2 = 1 - alpha;
  } else if (type === 'highpass') {
    b0 = (1 + cs) / 2;
    b1 = -(1 + cs);
    b2 = (1 + cs) / 2;
    a0 = 1 + alpha;
    a1 = -2 * cs;
    a2 = 1 - alpha;
  } else if (type === 'bandpass') {
    b0 = alpha;
    b1 = 0;
    b2 = -alpha;
    a0 = 1 + alpha;
    a1 = -2 * cs;
    a2 = 1 - alpha;
  } else if (type === 'notch') {
    b0 = 1;
    b1 = -2 * cs;
    b2 = 1;
    a0 = 1 + alpha;
    a1 = -2 * cs;
    a2 = 1 - alpha;
  } else if (type === 'allpass') {
    const g = Math.pow(10, gain / 20);
    b0 = (1 - alpha) * g;
    b1 = -2 * cs * g;
    b2 = (1 + alpha) * g;
    a0 = 1 + alpha;
    a1 = -2 * cs;
    a2 = 1 - alpha;
  } else if (type === 'lowshelf') {
    b0 = A * ((A + 1) - (A - 1) * cs + 2 * sqrtA * alpha);
    b1 = 2 * A * ((A - 1) - (A + 1) * cs);
    b2 = A * ((A + 1) - (A - 1) * cs - 2 * sqrtA * alpha);
    a0 = (A + 1) + (A - 1) * cs + 2 * sqrtA * alpha;
    a1 = -2 * ((A - 1) + (A + 1) * cs);
    a2 = (A + 1) + (A - 1) * cs - 2 * sqrtA * alpha;
  } else if (type === 'highshelf') {
    b0 = A * ((A + 1) + (A - 1) * cs + 2 * sqrtA * alpha);
    b1 = -2 * A * ((A - 1) + (A + 1) * cs);
    b2 = A * ((A + 1) + (A - 1) * cs - 2 * sqrtA * alpha);
    a0 = (A + 1) - (A - 1) * cs + 2 * sqrtA * alpha;
    a1 = 2 * ((A - 1) - (A + 1) * cs);
    a2 = (A + 1) - (A - 1) * cs - 2 * sqrtA * alpha;
  } else {
    b0 = 1 + alpha * A;
    b1 = -2 * cs;
    b2 = 1 - alpha * A;
    a0 = 1 + alpha / A;
    a1 = -2 * cs;
    a2 = 1 - alpha / A;
  }
  if (a0 === 0) {
    a0 = 1;
  }
  const out: EqBiquadCoeffs = {
    b0: b0 / a0,
    b1: b1 / a0,
    b2: b2 / a0,
    a1: a1 / a0,
    a2: a2 / a0
  };
  return out;
}

class Biquad {
  private b0: number = 1;
  private b1: number = 0;
  private b2: number = 0;
  private a1: number = 0;
  private a2: number = 0;
  private z1: number = 0;
  private z2: number = 0;

  design(type: string, freq: number, gain: number, q: number, sampleRate: number): void {
    const c = designBiquad(type, freq, gain, q, sampleRate);
    this.b0 = c.b0;
    this.b1 = c.b1;
    this.b2 = c.b2;
    this.a1 = c.a1;
    this.a2 = c.a2;
    this.z1 = 0;
    this.z2 = 0;
  }

  process(x: number): number {
    const y = this.b0 * x + this.z1;
    this.z1 = this.b1 * x - this.a1 * y + this.z2;
    this.z2 = this.b2 * x - this.a2 * y;
    return y;
  }

  reset(): void {
    this.z1 = 0;
    this.z2 = 0;
  }
}

export class EqProcessor {
  private bands: Biquad[] = [];
  private active: boolean = true;
  private sampleRate: number = 48000;

  setConfig(enabled: boolean, filters: EqFilter[], sampleRate: number): void {
    this.active = enabled;
    this.sampleRate = sampleRate > 0 ? sampleRate : 48000;
    const next: Biquad[] = [];
    if (enabled) {
      for (const f of filters) {
        if (!f.enabled) {
          continue;
        }
        const band = new Biquad();
        band.design(f.type, f.freq, f.gain, f.q, this.sampleRate);
        next.push(band);
      }
    }
    this.bands = next;
  }

  reset(): void {
    for (const b of this.bands) {
      b.reset();
    }
  }

  processS16(buffer: ArrayBuffer, channels: number): void {
    if (!this.active || this.bands.length === 0 || channels <= 0) {
      return;
    }
    const data = new Int16Array(buffer);
    const frames = Math.floor(data.length / channels);
    for (let frame = 0; frame < frames; frame++) {
      const base = frame * channels;
      for (let ch = 0; ch < channels; ch++) {
        const idx = base + ch;
        let sample = data[idx] / 32768;
        for (const band of this.bands) {
          sample = band.process(sample);
        }
        if (sample > 1) {
          sample = 1;
        } else if (sample < -1) {
          sample = -1;
        }
        data[idx] = Math.round(sample * 32767);
      }
    }
  }
}
