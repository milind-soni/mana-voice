import SwiftUI
import AppKit
import Carbon
import AVFoundation

final class AppDelegate:NSObject,NSApplicationDelegate,NSMenuDelegate {
    let studio=Studio()
    var widget:Widget!
    var window:NSWindow!
    var item:NSStatusItem!
    var testDirectory:URL?
    var checks=0
    private lazy var menuIcon:NSImage = {
        let image=Mascot.heads["Mascot"]!.copy() as! NSImage
        image.size=NSSize(width:21,height:21)
        image.isTemplate=true
        image.accessibilityDescription="Mana"
        return image
    }()
    func applicationDidFinishLaunching(_ notification:Notification){
        signal(SIGPIPE,SIG_IGN)
        if let dir=ProcessInfo.processInfo.environment["MANA_FIXTURE"] { testDirectory=URL(fileURLWithPath:dir) }
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:800,height:610),styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.title="Mana"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent=true
        window.isMovableByWindowBackground=true
        window.isReleasedWhenClosed=false
        window.minSize=NSSize(width:770,height:580)
        window.contentView=NSHostingView(rootView:StudioView(s:studio))
        window.center()
        widget=Widget(studio)
        if testDirectory != nil { selfTest(); return }
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        let menu=NSMenu()
        menu.delegate=self
        item.menu=menu
        studio.show = { [weak self] in self?.openWindow() }
        studio.refresh = { [weak self] in self?.update() }
        openWindow()
        studio.monitor()
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(activated(_:)),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        if studio.automatic {
            NSRunningApplication.runningApplications(withBundleIdentifier:"com.openai.codex").forEach(Destination.prepare)
        }
        studio.startEngine()
        update()
        NotificationCenter.default.addObserver(self, selector:#selector(update),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(sleeping),name:NSWorkspace.willSleepNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(sleeping),name:NSWorkspace.sessionDidResignActiveNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(waking),name:NSWorkspace.didWakeNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(waking),name:NSWorkspace.sessionDidBecomeActiveNotification,object:nil)
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(locked),name:Notification.Name("com.apple.screenIsLocked"),object:nil)
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(unlocked),name:Notification.Name("com.apple.screenIsUnlocked"),object:nil)
    }
    @objc func activated(_ notification:Notification){
        guard studio.automatic,!studio.suspended,let app=notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {return}
        Destination.prepare(app)
    }
    func applicationWillTerminate(_ notification:Notification){studio.quit()}
    func applicationDidBecomeActive(_ notification:Notification){
        if testDirectory == nil {studio.refreshPermissions()}
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{openWindow();return true}
    private var screenLocked=false
    @objc func locked(){screenLocked=true;studio.suspend()}
    @objc func unlocked(){screenLocked=false;waking()}
    @objc func sleeping(){studio.suspend()}
    @objc func waking(){if !screenLocked {studio.resume()}}
    @objc func update(){
        widget.update()
        item.button?.image=studio.phase == .recording ? NSImage(systemSymbolName:"record.circle.fill",accessibilityDescription:"Recording") : menuIcon
        item.button?.toolTip="Mana · "+studio.status
    }
    @objc func openWindow(){
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
    }
    @objc func openHome(){studio.page = .home;openWindow()}
    @objc func openSettings(){studio.page = .preferences;openWindow()}
    @objc func openHistory(){studio.page = .recent;openWindow()}
    @objc func toggle(){studio.toggle()}
    @objc func cancel(){studio.cancel()}
    @objc func copyLast(){if let last=studio.history.first {studio.copy(last.text)}}
    @objc func toggleWidget(){studio.widget.toggle()}
    @objc func quit(){NSApp.terminate(nil)}
    func menuNeedsUpdate(_ menu:NSMenu){
        menu.removeAllItems()
        menu.autoenablesItems=false
        func add(_ title:String,_ action:Selector,_ enabled:Bool=true) {
            let i=NSMenuItem(title:title,action:action,keyEquivalent:"")
            i.target=self;i.isEnabled=enabled;menu.addItem(i)
        }
        add("Mana  ·  "+studio.status,#selector(openHome))
        add("Hold "+studio.shortcut.rawValue,#selector(openSettings),false)
        menu.addItem(.separator())
        if studio.phase == .thinking || studio.phase == .recording {
            if studio.phase == .recording {add("Finish dictation",#selector(toggle))}
            add("Cancel",#selector(cancel))
        } else {
            add(studio.phase == .failed ? "Restart engine":"Start dictation",#selector(toggle))
        }
        add("Copy last dictation",#selector(copyLast),!studio.history.isEmpty)
        add("Recents",#selector(openHistory))
        menu.addItem(.separator())
        add(studio.widget ? "Hide idle widget":"Show idle widget",#selector(toggleWidget))
        add("Settings…",#selector(openSettings))
        add("Quit Mana",#selector(quit))
    }
    func snapshot(_ view:NSView,_ name:String){
        view.layoutSubtreeIfNeeded()
        guard let dir=testDirectory,let rep=view.bitmapImageRepForCachingDisplay(in:view.bounds) else {return}
        view.cacheDisplay(in:view.bounds,to:rep)
        try? rep.representation(using:.png,properties:[:])?.write(to:dir.appendingPathComponent(name+".png"))
    }
    func selfTest(){
        precondition(menuIcon.isTemplate && !Mascot.heads["Mascot"]!.isTemplate)
        let preview=NSHostingView(rootView:HStack(spacing:0){
            Image(nsImage:menuIcon).foregroundStyle(.white).frame(width:52,height:30).background(Color(white:0.12))
            Image(nsImage:menuIcon).foregroundStyle(.black).frame(width:52,height:30).background(Color(white:0.94))
        })
        preview.frame=NSRect(origin:.zero,size:preview.fittingSize)
        snapshot(preview,"menu")
        var hold=Hold()
        let pair:CGEventFlags=[.maskControl,.maskAlternate]
        precondition(hold.step(.maskControl,count:5,mode:.controlOption) == .none)
        precondition(hold.step(pair,count:5,mode:.controlOption) == .begin)
        precondition(hold.step(pair,count:5,mode:.controlOption) == .none)
        precondition(hold.step(.maskAlternate,count:5,mode:.controlOption) == .finish)
        precondition(hold.step(pair,count:5,mode:.controlOption) == .begin)
        precondition(hold.step(pair,count:6,mode:.controlOption) == .cancel)
        precondition(hold.step(pair,count:6,mode:.controlOption) == .none)
        precondition(hold.step([],count:6,mode:.controlOption) == .none)
        precondition(hold.step(pair,count:6,mode:.controlOption) == .begin)
        precondition(hold.step(pair.union(.maskShift),count:6,mode:.controlOption) == .cancel)
        precondition(!widget.panel.canBecomeKey && !widget.panel.canBecomeMain)
        studio.mic = .notDetermined
        studio.trusted=false
        studio.phase = .idle
        window.setFrameOrigin(NSPoint(x:-6000,y:-6000))
        window.orderBack(nil)
        let origin=NSPoint(x:-5000,y:-5000)
        widget.panel.setFrame(NSRect(origin:origin,size:Widget.idleSize),display:true)
        widget.panel.orderBack(nil)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.35){
            self.snapshot(self.window.contentView!,"home")
            self.snapshot(self.widget.panel.contentView!,"idle")
            self.studio.phase = .recording
            self.studio.elapsed=4
            self.studio.levels=(0..<25).map { CGFloat(0.03+abs(sin(Double($0)))*0.68) }
            self.widget.panel.setFrame(NSRect(origin:origin,size:Widget.recordingSize),display:true)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.3){
                self.snapshot(self.widget.panel.contentView!,"pill")
                self.studio.phase = .idle
                self.studio.levels=Array(repeating:0,count:25)
                self.studio.page = .preferences
                DispatchQueue.main.asyncAfter(deadline:.now()+0.25){
                    self.snapshot(self.window.contentView!,"settings")
                    self.studio.page = .home
                    self.studio.refresh = { [weak self] in self?.checkEngine() }
                    self.studio.startEngine()
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+75){print("Timeout");exit(2)}
    }
    func checkEngine(){
        FileHandle.standardError.write(Data(("Fixture "+studio.status+" "+String(checks)+" "+studio.message+"\n").utf8))
        if studio.phase == .failed {print("Engine failed"); exit(3)}
        guard studio.phase == .idle else {return}
        if checks==0 {
            checks=1
            let input=FixtureInput()
            studio.makeCapture={input}
            studio.mic = .authorized
            studio.destination={nil}
            studio.handleShortcut(studio.shortcut.flags,count:10)
            precondition(studio.phase == .recording && studio.loading)
            studio.sample=true
            input.feed()
            studio.handleShortcut([],count:10)
            precondition(studio.phase == .thinking && studio.loading)
        } else if checks==1 {
            guard let result=studio.history.first, result.reply.emphasis?.lowercased().contains("won")==true, result.reply.choices?.count==15 else {print("Missing transcription");exit(4)}
            print("Native sample:",result.text)
            checks=2
            studio.example(1)
        } else if checks==2 {
            guard studio.history.count==2,let last=studio.history.first,let next=last.reply.choices?.last else{print("No recent or style choices");exit(5)}
            checks=3
            studio.choose(next.face)
            precondition(studio.history[0].text.hasSuffix(next.face))
            studio.choose("")
            precondition(studio.history[0].text==last.reply.emphasis)
            studio.choose(last.chosen)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.45){
                self.snapshot(self.window.contentView!,"last")
                self.studio.clear()
                precondition(self.studio.history.isEmpty)
                self.studio.quit()
                print("Passed modifier transitions, nonactivating panel, sample transcription, 15 choices, recents and clearing")
                exit(0)
            }
        }
    }
}

@main
enum EntryPoint {
    static func main(){
        let app=NSApplication.shared
        if ProcessInfo.processInfo.environment["MANA_FIXTURE"]==nil,let id=Bundle.main.bundleIdentifier,
           let existing=NSRunningApplication.runningApplications(withBundleIdentifier:id).first(where:{$0.processIdentifier != getpid()}) {
            existing.activate(options:[])
            return
        }
        let delegate=AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
}

private final class FixtureInput:AudioStream {
    let audio=AudioBuffer()
    let file:AVAudioFile
    init(){
        let home=Bundle.main.object(forInfoDictionaryKey:"ManaHome") as! String
        file=try! AVAudioFile(forReading:URL(fileURLWithPath:home+"/examples/won.wav"))
    }
    func open(preRoll:Bool, failed:@escaping ()->Void) {
        audio.configure(rate:Int(file.processingFormat.sampleRate),preRoll:preRoll)
    }
    func feed(){
        let buffer=AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:512)!
        while file.framePosition<file.length {
            try! file.read(into:buffer,frameCount:512)
            precondition(buffer.frameLength>0)
            audio.consume(buffer.floatChannelData![0],frames:Int(buffer.frameLength),stride:buffer.stride)
        }
    }
    func close(){}
}
