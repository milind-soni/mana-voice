class Mic extends AudioWorkletProcessor {
  process(inputs){
    const channels=inputs[0]
    if(channels.length){
      const samples=channels[0].slice()
      this.port.postMessage(samples,[samples.buffer])
    }
    return true
  }
}
registerProcessor('local-mic',Mic)
