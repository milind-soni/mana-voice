import AVFoundation
import Foundation

final class AudioBuffer {
    private let lock=NSLock()
    private var ring=[Float]()
    private var cursor=0
    private var buffered=0
    private var recording=false
    private var rate=0
    private var bytes=Data()
    private var prefix=0
    private var volume:Float=0
    var level:Double { lock.withLock { Double(volume) } }

    func configure(rate:Int, preRoll:Bool) {
        lock.withLock {
            self.rate=rate
            ring=[Float](repeating:0,count:preRoll ? rate*450/1000 : 0)
            cursor=0
            buffered=0
            if recording {initializeTake()}
        }
    }

    func start(includeLeadIn:Bool) {
        lock.withLock {
            recording=true
            if !includeLeadIn {buffered=0}
            if rate>0 {initializeTake()}
        }
    }

    private func initializeTake(){
        var value=UInt32(rate).littleEndian
        bytes=withUnsafeBytes(of:&value){Data($0)}
        bytes.reserveCapacity(4+rate*84)
        prefix=buffered
        if buffered>0 {
            let start=(cursor+ring.count-buffered)%ring.count
            let first=min(buffered,ring.count-start)
            ring.withUnsafeBytes { raw in
                bytes.append(contentsOf:raw.bindMemory(to:UInt8.self)[start*4..<(start+first)*4])
                bytes.append(contentsOf:raw.bindMemory(to:UInt8.self)[0..<(buffered-first)*4])
            }
        }
        cursor=0
        buffered=0
    }

    func consume(_ samples:UnsafePointer<Float>, frames:Int, stride:Int){
        lock.withLock {
            guard rate>0, frames>0 else {return}
            if !recording {
                guard !ring.isEmpty else {return}
                for i in 0..<frames {
                    ring[cursor]=samples[i*stride]
                    cursor+=1
                    if cursor==ring.count {cursor=0}
                }
                buffered=min(ring.count,buffered+frames)
                return
            }
            let count=min(frames,rate*20+prefix-(bytes.count-4)/4)
            guard count>0 else {return}
            var energy:Float=0
            if stride==1 {bytes.append(UnsafeRawPointer(samples).assumingMemoryBound(to:UInt8.self),count:count*4)}
            for i in 0..<count {
                var sample=samples[i*stride]
                energy+=sample*sample
                if stride != 1 {withUnsafeBytes(of:&sample) {bytes.append(contentsOf:$0)}}
            }
            volume=min(1,sqrt(energy/Float(count))*8)
        }
    }

    func finish() -> Data? {
        lock.withLock {
            defer {
                recording=false
                bytes=Data()
                volume=0
                prefix=0
            }
            guard recording,rate>0,bytes.count>=4 else {return nil}
            let frames=(bytes.count-4)/4
            guard frames>=rate*350/1000, frames-prefix>=rate*150/1000 else {return nil}
            return bytes
        }
    }
}

protocol AudioStream:AnyObject {
    var audio:AudioBuffer {get}
    func open(preRoll:Bool, failed:@escaping ()->Void)
    func close()
}

final class Capture:AudioStream {
    private static let queue=DispatchQueue(label:"Mana.mic",qos:.userInitiated)
    private var engine:AVAudioEngine?
    private var observer:NSObjectProtocol?
    let audio=AudioBuffer()

    func open(preRoll:Bool, failed:@escaping ()->Void) {
        Self.queue.async { [self] in
            let engine=AVAudioEngine()
            let input=engine.inputNode
            let format=input.outputFormat(forBus:0)
            guard (8000...384000).contains(format.sampleRate),format.channelCount>0,
                  format.commonFormat == .pcmFormatFloat32 else {
                DispatchQueue.main.async {failed()}
                return
            }
            audio.configure(rate:Int(format.sampleRate.rounded()),preRoll:preRoll)
            input.installTap(onBus:0,bufferSize:512,format:format) { [audio] buffer,_ in
                if let samples=buffer.floatChannelData?[0] {
                    audio.consume(samples,frames:Int(buffer.frameLength),stride:buffer.stride)
                }
            }
            do {
                try engine.start()
                self.engine=engine
                observer=NotificationCenter.default.addObserver(forName:.AVAudioEngineConfigurationChange,object:engine,queue:.main) { _ in failed() }
            } catch {
                input.removeTap(onBus:0)
                DispatchQueue.main.async {failed()}
            }
        }
    }

    func close(){
        Self.queue.async { [self] in
            if let observer {NotificationCenter.default.removeObserver(observer)}
            observer=nil
            engine?.inputNode.removeTap(onBus:0)
            engine?.stop()
            engine=nil
        }
    }
}
