// Average samples into 50 ms mono frames at the call service's 16 kHz rate.
class Microphone extends AudioWorkletProcessor {
  constructor() {
    super();
    this.frame = new Int16Array(800);
    this.index = this.phase = this.sum = this.count = 0;
  }
  process(inputs) {
    const input = inputs[0][0];
    if (!input) return true;
    for (const sample of input) {
      this.sum += sample;
      this.count++;
      this.phase += 16000;
      if (this.phase < sampleRate) continue;
      this.phase -= sampleRate;
      this.frame[this.index++] = Math.max(-32768, Math.min(32767, this.sum / this.count * 32768));
      this.sum = this.count = 0;
      if (this.index === this.frame.length) {
        this.port.postMessage(this.frame.buffer, [this.frame.buffer]);
        this.frame = new Int16Array(800);
        this.index = 0;
      }
    }
    return true;
  }
}
registerProcessor('starry-mic', Microphone);
