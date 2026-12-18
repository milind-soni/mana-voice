import Foundation
import AppKit
import AVFoundation

final class SimulatedInput:AudioStream {
    let audio=AudioBuffer()
    var closed=false
    var fail:(()->Void)?
    func open(preRoll:Bool, failed:@escaping ()->Void){
        audio.configure(rate:16000,preRoll:preRoll)
        fail=failed
    }
    func close(){closed=true}
    func feed(_ count:Int){
        let samples=[Float](repeating:0.12,count:count)
        audio.consume(samples,frames:count,stride:1)
    }
}

final class SimulatedWorker:SpeechWorker {
    var onReply:((Reply)->Void)?
    var onExit:(()->Void)?
    var writes=[Data]()
    var closed=false
    func launch() throws {}
    func send(_ data:Data){writes.append(data)}
    func close(){closed=true}
    func ready(){onReply?(Reply(ready:true))}
    func answer(){onReply?(Reply(raw:"Hello",emphasis:"HELLO"))}
}

@main
enum Lifecycle {
    static func bufferTests(){
        for rate in [16000,44100,48000] {
            let buffer=AudioBuffer()
            let lead=rate*450/1000
            buffer.configure(rate:rate,preRoll:true)
            let initial=(0..<(rate+13)).map {Float($0)}
            buffer.consume(initial,frames:initial.count,stride:1)
            buffer.start(includeLeadIn:true)
            let spoken=[Float](repeating:-0.5,count:rate)
            buffer.consume(spoken,frames:rate,stride:1)
            let data=buffer.finish()!
            precondition(data.count==4+4*(lead+rate))
            precondition(data.withUnsafeBytes{$0.loadUnaligned(as:UInt32.self)}==rate)
            precondition(data.dropFirst(4).prefix(4*lead)==initial.suffix(lead).withUnsafeBytes{Data($0)})
            buffer.start(includeLeadIn:true)
            buffer.consume(spoken,frames:rate,stride:1)
            precondition(buffer.finish()!.count==4+4*rate)
            buffer.consume(initial,frames:initial.count,stride:1)
            buffer.start(includeLeadIn:true)
            buffer.consume(spoken,frames:rate/10,stride:1)
            precondition(buffer.finish()==nil)
            buffer.consume(initial,frames:initial.count,stride:1)
            buffer.start(includeLeadIn:false)
            buffer.consume(initial,frames:rate/2,stride:2)
            precondition(buffer.finish()!.count==4+2*rate)
            buffer.start(includeLeadIn:true)
            for _ in 0..<22 {buffer.consume(spoken,frames:rate,stride:1)}
            precondition(buffer.finish()!.count==4+80*rate)
        }
        let cold=AudioBuffer()
        cold.start(includeLeadIn:false)
        cold.configure(rate:16000,preRoll:false)
        cold.consume([Float](repeating:0.1,count:8000),frames:8000,stride:1)
        precondition(cold.finish()!.count==32004)
    }
    static func main(){
        bufferTests()
        let s=Studio()
        var workers=[SimulatedWorker]()
        var inputs=[SimulatedInput]()
        s.makeWorker={let w=SimulatedWorker();workers.append(w);return w}
        s.makeCapture={let i=SimulatedInput();inputs.append(i);return i}
        s.destination={nil}
        s.mic = .authorized
        var key:UInt32=1
        func press(){s.handleShortcut(s.shortcut.flags,count:key)}
        func release(){s.handleShortcut([],count:key)}
        s.startEngine()
        let first=workers[0]
        let t=ProcessInfo.processInfo.systemUptime
        press()
        precondition(s.phase == .recording && s.loading)
        print("Simulated press to recording ms",(ProcessInfo.processInfo.systemUptime-t)*1000)
        inputs.last!.feed(8000)
        release()
        precondition(s.phase == .thinking && first.writes.count==1)
        first.ready()
        precondition(s.phase == .thinking && !s.loading)
        first.answer()
        precondition(s.history.count==1 && s.canStart)
        s.lastUse=Date().addingTimeInterval(-61)
        press()
        precondition(first.writes.last==Data([0]))
        inputs.last!.feed(9000)
        key+=1
        press()
        release()
        precondition(s.canStart && first.writes.count==2)
        s.releaseIfIdle(at:Date().addingTimeInterval(301))
        precondition(s.parked && first.writes.last==Data([4]))
        press()
        precondition(!s.parked && s.loading && first.writes.last==Data([0]))
        first.ready()
        precondition(s.phase == .recording)
        s.cancel()
        release()
        s.releaseIfIdle(at:Date().addingTimeInterval(1801))
        precondition(first.closed && s.engine==nil)
        press()
        let second=workers.last!
        precondition(s.phase == .recording && s.loading && workers.count==2)
        first.ready()
        first.answer()
        precondition(s.phase == .recording && s.loading)
        second.ready()
        precondition(s.phase == .recording && !s.loading)
        inputs.last!.feed(9000)
        release()
        s.cancel()
        second.answer()
        precondition(s.history.count==1 && s.phase == .idle)
        press()
        inputs.last!.feed(6000)
        second.onExit?()
        precondition(s.phase == .recording)
        release()
        precondition(workers.count==3 && workers.last!.writes.count==1)
        workers.last!.ready()
        workers.last!.answer()
        precondition(s.history.count==2)
        press()
        inputs.last!.fail?()
        release()
        precondition(s.phase == .idle && s.capture==nil)
        press()
        inputs.last!.feed(9000)
        s.suspend()
        release()
        precondition(s.capture==nil && s.engine==nil && !s.taking && !s.canStart)
        precondition(inputs.allSatisfy{$0.closed})
        s.quit()
        print("Passed pre-roll, cold start, release while loading, cancellation, idle wake, crash recovery, sleep and stale responses")
    }
}
