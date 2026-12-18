import Carbon
import Cocoa
import AVFoundation
import SwiftUI

enum Phase: Equatable { case idle, recording, thinking, failed }
enum WidgetAction { case open, enableAccess, insert(UUID) }
enum Mode: String,CaseIterable { case expressive="Kaomoji", emphasis="Emphasis", plain="Plain" }
enum Page: String,CaseIterable {
    case home="Dictation", recent="Recents", preferences="Settings"
    var icon:String {
        switch self {case .home:return "waveform";case .recent:return "clock.arrow.circlepath";case .preferences:return "slider.horizontal.3"}
    }
}
struct Entry:Identifiable {
    let id = UUID()
    var text:String
    let when=Date()
    let sample:Bool
    let reply:Reply
    var chosen:String
}
final class Studio: ObservableObject {
    @Published var phase:Phase = .idle
    @Published var loading=false
    @Published var page:Page = .home
    @Published var message=""
    @Published var elapsed=0
    @Published var levels=[CGFloat](repeating:0,count:25)
    @Published var history=[Entry]()
    @Published var mic=AVCaptureDevice.authorizationStatus(for:.audio)
    @Published var trusted=AXIsProcessTrusted()
    @Published var shortcut=KeyMode(rawValue: UserDefaults.standard.string(forKey:"shortcut") ?? "") ?? .controlOption {
        didSet { UserDefaults.standard.set(shortcut.rawValue,forKey:"shortcut") }
    }
    @Published var mode=Mode(rawValue:UserDefaults.standard.string(forKey:"mode") ?? "") ?? .expressive {
        didSet { UserDefaults.standard.set(mode.rawValue,forKey:"mode") }
    }
    @Published var widget=UserDefaults.standard.object(forKey:"widget") as? Bool ?? true {
        didSet { UserDefaults.standard.set(widget,forKey:"widget"); refresh?() }
    }
    @Published var automatic=UserDefaults.standard.object(forKey:"automatic") as? Bool ?? true {
        didSet { UserDefaults.standard.set(automatic,forKey:"automatic") }
    }
    var refresh:(()->Void)?
    var show:(()->Void)?
    @Published var preRoll=UserDefaults.standard.bool(forKey:"preRoll") {
        didSet { UserDefaults.standard.set(preRoll,forKey:"preRoll"); syncInput() }
    }
    var makeWorker:()->SpeechWorker = {Worker()}
    var makeCapture:()->AudioStream = {Capture()}
    var destination:()->Destination? = {Destination.current()}
    var engine:SpeechWorker?
    var capture:AudioStream?
    var suspended=false
    private(set) var parked=false
    var lastUse=Date()
    var lastMicError=Date.distantPast
    var localMonitor:Any?
    var globalMonitor:Any?
    var target:Destination?
    var taking=false, held=false, discarded=false
    var generation=UUID()
    var sample=false
    var began=Date()
    var lastFrame=Date.distantPast
    var lastPermission=Date.distantPast
    var chord=Hold()
    var timer:Timer?
    var toast=UUID()
    var widgetAction:WidgetAction = .open
    var latest:[String]=[]
    var pendingPermission=false
    var canStart:Bool { !suspended && (phase == .idle || phase == .failed) && !taking }
    var status:String {
        switch phase {
        case .idle:return loading ? "Warming up…" : "Ready"
        case .recording:return "Listening"
        case .thinking:return discarded ? "Cancelling…" : (loading ? "Warming up…" : "Transcribing…")
        case .failed:return "Engine offline"
        }
    }
    func startEngine(){
        guard !suspended else {return}
        if let engine {
            if parked {
                parked=false
                loading=true
                lastUse=Date()
                engine.send(Data([0]))
                watchStartup(engine)
                refresh?()
            }
            return
        }
        if phase == .failed {phase = .idle}
        loading=true
        lastUse=Date()
        let worker = makeWorker()
        engine=worker
        worker.onReply = { [weak self,weak worker] reply in
            guard let self,let worker,self.engine === worker else {return}
            self.received(reply)
        }
        worker.onExit = { [weak self,weak worker] in
            guard let self,let worker,self.engine === worker else {return}
            self.failed()
        }
        do { try worker.launch() } catch { failed();return }
        refresh?()
        watchStartup(worker)
    }
    private func watchStartup(_ worker:SpeechWorker){
        DispatchQueue.main.asyncAfter(deadline:.now()+90) { [weak self,weak worker] in
            guard let self,let worker,self.loading,self.engine === worker else {return}
            self.failed()
        }
    }
    func unload(){
        let old=engine
        engine=nil
        loading=false
        parked=false
        old?.close()
    }
    func failed(){
        unload()
        if phase == .recording {return}
        target=nil; taking=false; held=false
        phase = .failed
        note("Restart engine",4)
    }
    func releaseIfIdle(at now:Date) {
        guard phase == .idle,let engine,!loading else {return}
        let idle=now.timeIntervalSince(lastUse)
        if idle>=1800 {unload()}
        else if idle>=300 && !parked {
            parked=true
            engine.send(Data([4]))
        }
    }
    func stopInput(){
        let old=capture
        capture=nil
        old?.close()
    }
    func openInput() -> AudioStream {
        if let capture {return capture}
        let stream=makeCapture()
        capture=stream
        stream.open(preRoll:preRoll) { [weak self,weak stream] in
            guard let self,let stream,self.capture === stream else {return}
            self.lastMicError=Date()
            self.stopInput()
            if self.phase == .recording {
                self.held=false
                self.target=nil
                self.phase = .idle
            }
            self.note("Check microphone",3)
        }
        return stream
    }
    func syncInput(){
        if suspended || mic != .authorized {
            if phase == .recording { cancel() }
            stopInput()
        } else if phase != .recording {
            if !preRoll || IsSecureEventInputEnabled() {stopInput()}
            else if Date().timeIntervalSince(lastMicError)>5 {_=openInput()}
        }
    }
    func suspend(){
        toast=UUID();message="";widgetAction = .open
        suspended=true
        cancel()
        stopInput()
        unload()
        taking=false;held=false;target=nil
        phase = .idle
        refresh?()
    }
    func resume(){
        suspended=false
        refreshPermissions()
    }
    func monitor(){
        syncInput()
        globalMonitor=NSEvent.addGlobalMonitorForEvents(matching:.flagsChanged) { [weak self] _ in self?.readShortcut() }
        localMonitor=NSEvent.addLocalMonitorForEvents(matching:.flagsChanged) { [weak self] event in
            self?.readShortcut()
            return event
        }
        timer=Timer(timeInterval:0.025,repeats:true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer!,forMode:.common)
    }
    func readShortcut(){
        guard !suspended else {return}
        let flags=CGEventSource.flagsState(.combinedSessionState)
        let count=CGEventSource.counterForEventType(.combinedSessionState,eventType:.keyDown)
        handleShortcut(flags,count:count)
    }
    func handleShortcut(_ flags:CGEventFlags,count:UInt32){
        switch chord.step(flags,count:count,mode:shortcut){
        case .begin: begin(fromKeys:true)
        case .finish: if held { finish() }
        case .cancel: if held { cancel() }
        case .none:break
        }
    }
    func tick(){
        guard !suspended else {return}
        readShortcut()
        let now=Date()
        if now.timeIntervalSince(lastPermission)>1 {
            refreshPermissions()
            releaseIfIdle(at:now)
        }
        if phase == .recording || phase == .thinking {
            if CGEventSource.keyState(.combinedSessionState,key:53) { cancel(); return }
        }
        if phase == .recording && now.timeIntervalSince(lastFrame)>0.045 {
            let t=Int(now.timeIntervalSince(began))
            if t>=20 { finish(); return }
            if t != elapsed { elapsed=t }
            lastFrame=now
            levels=Array(levels.dropFirst())+[CGFloat(capture?.audio.level ?? 0)]
        }
    }
    func note(_ text:String,_ duration:Double=2.2,action:WidgetAction = .open){
        let id=UUID()
        toast=id
        widgetAction=action
        message=text
        refresh?()
        DispatchQueue.main.asyncAfter(deadline:.now()+duration) { [weak self] in
            guard let self,self.toast==id else { return }
            self.message=""
            self.widgetAction = .open
            self.refresh?()
        }
    }
    func privacy(_ name:String){
        if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_"+name) { NSWorkspace.shared.open(url) }
    }
    func askMic(){
        if pendingPermission {return}
        if mic == .notDetermined {
            pendingPermission=true
            AVCaptureDevice.requestAccess(for:.audio) { ok in
                DispatchQueue.main.async {
                    self.mic=AVCaptureDevice.authorizationStatus(for:.audio)
                    self.pendingPermission=false
                    self.note(ok ? "Ready · Hold to speak" : "Microphone off")
                }
            }
        } else if mic != .authorized {privacy("Microphone")}
    }
    func refreshPermissions(){
        lastPermission=Date()
        let status=AVCaptureDevice.authorizationStatus(for:.audio)
        if status != mic {mic=status}
        syncInput()
        let ax=AXIsProcessTrusted()
        if ax != trusted {trusted=ax}
        if ax, case .enableAccess=widgetAction, phase == .idle, automatic,
           let entry=history.first, !entry.sample {offerInsertion(entry)}
    }
    func askAX(){
        refreshPermissions()
        guard !trusted else {return}
        let options=[kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(options) {privacy("Accessibility")}
    }
    func toggle(){
        if phase == .recording { finish() }
        else if phase == .failed { startEngine() }
        else if phase == .idle { begin(fromKeys:false) }
    }
    func begin(fromKeys:Bool){
        guard canStart else {return}
        if mic != .authorized {
            if fromKeys {show?();page = .home}
            askMic()
            return
        }
        let dest=destination()
        if IsSecureEventInputEnabled() || dest?.secure == true {
            stopInput()
            note("Secure field · paused")
            return
        }
        openInput().audio.start(includeLeadIn:fromKeys && preRoll)
        target=dest;held=fromKeys
        sample=false;discarded=false
        began=Date();elapsed=0;levels=Array(repeating:0,count:25)
        phase = .recording
        toast=UUID();message="";widgetAction = .open
        refresh?()
        if engine==nil || parked {startEngine()}
        else if !loading && began.timeIntervalSince(lastUse)>=60 {engine?.send(Data([0]))}
        lastUse=began
    }
    func finish(){
        guard phase == .recording, let rec=capture else {return}
        held=false
        let packet=rec.audio.finish()
        if !preRoll {stopInput()}
        guard let audio=packet else {
            target=nil;phase = .idle;note("Hold a little longer");return
        }
        request(audio)
    }
    func example(_ n:UInt8){
        guard canStart else {return}
        target=nil;sample=true
        request(Data([n]))
    }
    func request(_ data:Data){
        generation=UUID()
        let id=generation
        discarded=false;taking=true;phase = .thinking;message="";widgetAction = .open
        if engine==nil || parked {startEngine()}
        guard let engine else {return}
        refresh?()
        engine.send(data)
        DispatchQueue.main.asyncAfter(deadline:.now()+(loading ? 130:40)) { [weak self] in
            guard let self,self.generation==id,self.taking else {return}
            self.failed()
        }
    }
    func cancel(){
        if phase == .thinking {discarded=true;target=nil;refresh?();return}
        guard phase == .recording else {return}
        held=false
        _=capture?.audio.finish()
        stopInput();target=nil
        phase = .idle;note("Cancelled",1)
    }
    func text(_ reply:Reply, face:String) -> String {
        if mode == .plain {return reply.raw ?? ""}
        return (reply.emphasis ?? "") + (mode == .expressive && !face.isEmpty ? " "+face : "")
    }
    func received(_ r:Reply){
        lastUse=Date()
        if r.ready==true {loading=false;refresh?();return}
        guard taking else {return}
        taking=false;phase = .idle
        let dest=target
        target=nil
        if discarded { note("Cancelled",1);return }
        if let problem=r.problem {note(problem,3);return}
        guard let raw=r.raw,!raw.isEmpty else {note("No speech detected");return}
        var face=r.face ?? ""
        if !face.isEmpty,mode == .expressive {
            face=r.choices?.first(where:{$0.close && !latest.contains($0.face)})?.face ?? face
            latest=Array(([face]+latest).prefix(2))
        }
        let output=text(r,face:face)
        let entry=Entry(text:output,sample:sample,reply:r,chosen:face)
        history.insert(entry,at:0)
        if history.count>20 {history.removeLast()}
        guard !sample, automatic else {note("Ready in Recents",1.4);return}
        deliver(entry,to:dest)
    }
    func deliver(_ entry:Entry,to target:Destination?,until deadline:TimeInterval=ProcessInfo.processInfo.systemUptime+3){
        trusted=AXIsProcessTrusted()
        guard trusted else {
            note("Enable Accessibility to type",15,action:.enableAccess)
            return
        }
        switch target?.attempt(entry.text,current:destination) {
        case .inserted: note("Done",1)
        case .waiting where ProcessInfo.processInfo.systemUptime < deadline:
            if message != "Inserting…" {note("Inserting…",4)}
            let token=toast
            DispatchQueue.main.asyncAfter(deadline:.now()+0.08) { [weak self] in
                guard let self,self.toast==token,self.phase == .idle,!self.suspended,self.automatic,
                      self.history.first?.id==entry.id,self.history.first?.text==entry.text else {return}
                self.deliver(entry,to:target,until:deadline)
            }
        default: offerInsertion(entry)
        }
    }
    func offerInsertion(_ entry:Entry){
        note("Focus a text field · Click to insert",12,action:.insert(entry.id))
    }
    func tapMessage(){
        switch widgetAction {
        case .open:show?()
        case .enableAccess:askAX()
        case .insert(let id):
            guard canStart, automatic, let entry=history.first, entry.id == id else {return}
            deliver(entry,to:destination())
        }
    }
    func copy(_ text:String){
        guard !text.isEmpty else {return}
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text,forType:.string)
        note("Copied",1.2)
    }
    func choose(_ face:String){
        guard let last=history.first else{return}
        history[0].chosen=face
        history[0].text=(last.reply.emphasis ?? "")+(face.isEmpty ? "" : " "+face)
    }
    func clear(){history.removeAll();latest.removeAll();message="";refresh?()}
    func quit(){
        timer?.invalidate()
        if let globalMonitor {NSEvent.removeMonitor(globalMonitor)}
        if let localMonitor {NSEvent.removeMonitor(localMonitor)}
        stopInput()
        unload()
    }
}
