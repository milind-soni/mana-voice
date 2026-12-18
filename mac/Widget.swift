import AppKit
import SwiftUI

struct Pill:View {
    @ObservedObject var s:Studio
    @State private var hovering=false
    var body:some View {
        HStack(spacing:10){
            switch s.phase {
            case .idle:
                if s.message.isEmpty {
                    Button { s.toggle() } label:{
                        HStack(spacing:4){
                            ForEach([5,10,15,7,12],id:\.self){n in
                                Capsule().fill(hovering ? Color.white:sunflower)
                                    .frame(width:3,height:CGFloat(n))
                            }
                        }.frame(maxWidth:.infinity,maxHeight:.infinity).contentShape(Capsule())
                    }.help("Click to dictate or hold "+s.shortcut.rawValue)
                } else {
                    Button(action:s.tapMessage) {
                        Text(s.message).lineLimit(1).truncationMode(.tail)
                            .frame(maxWidth:.infinity,maxHeight:.infinity).contentShape(Capsule())
                    }.help(s.message)
                }
            case .recording:
                Button{ s.cancel() }label:{Image(systemName:"xmark").frame(width:25,height:25).background(.white.opacity(0.13),in:Circle())}.help("Cancel · Esc")
                Text(String(format:"0:%02d",s.elapsed)).monospacedDigit().font(.system(size:12,weight:.medium))
                HStack(alignment:.center,spacing:2){
                    ForEach(0..<25,id:\.self){i in
                        Capsule().fill(i>18 ? sunflower:Color.white.opacity(0.88))
                            .frame(width:2.5,height:3+21*sqrt(s.levels[i]))
                    }
                }.animation(.linear(duration:0.06),value:s.levels)
                Button{ s.finish() }label:{Image(systemName:"checkmark").foregroundStyle(Color(white:0.10)).frame(width:25,height:25).background(sunflower,in:Circle())}.help("Finish")
            case .thinking:
                ProgressView().controlSize(.small).colorScheme(.dark)
                Text(s.status)
                Button {s.cancel()} label:{ Image(systemName:"xmark").frame(width:19,height:19) }.help("Cancel · Esc")
            case .failed:
                Button("Retry engine", action:s.startEngine)
            }
        }.padding(.horizontal,s.phase == .recording ? 10:7)
        .font(.system(size:13,weight:.medium,design:.rounded))
        .buttonStyle(.plain).foregroundStyle(.white)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(hovering && s.phase == .idle ? Color(white:0.20) : Color(white:0.085).opacity(0.98),in:Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.19),lineWidth:1))
        .onHover{ hovering=$0 }
    }
}
final class Panel:NSPanel {
    override var canBecomeKey:Bool {false}
    override var canBecomeMain:Bool {false}
}
final class Widget {
    static let idleSize=NSSize(width:62,height:28)
    static let recordingSize=NSSize(width:248,height:44)
    let studio:Studio
    let panel=Panel(contentRect:NSRect(origin:.zero,size:Widget.idleSize),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    init(_ s:Studio){
        studio=s
        panel.isOpaque=false
        panel.backgroundColor = .clear
        panel.hasShadow=true
        panel.hidesOnDeactivate=false
        panel.isReleasedWhenClosed=false
        panel.becomesKeyOnlyIfNeeded=true
        panel.isFloatingPanel=true
        panel.level = .statusBar
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.stationary]
        let view=NSHostingView(rootView:Pill(s:s))
        view.sizingOptions=[]
        panel.contentView=view
        panel.setAccessibilityLabel("Mana dictation widget")
    }
    func update(){
        let s=studio
        guard s.phase != .idle || s.widget || !s.message.isEmpty else { panel.orderOut(nil);return }
        let size:NSSize
        switch s.phase {
        case .recording:size=Self.recordingSize
        case .idle:
            if s.message.isEmpty {size=Self.idleSize}
            else {
                let w=(s.message as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:13,weight:.medium)]).width
                size=NSSize(width:min(400,max(104,ceil(w)+55)),height:38)
            }
        case .thinking:size=NSSize(width:189,height:43)
        case .failed:size=NSSize(width:140,height:38)
        }
        let screen=NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) ?? NSScreen.main
        guard let frame=screen?.visibleFrame else {return}
        let rect=NSRect(x:(frame.midX-size.width/2).rounded(),y:frame.minY+14,width:size.width,height:size.height)
        panel.setFrame(rect,display:true)
        if !panel.isVisible {panel.orderFrontRegardless()}
    }
}
