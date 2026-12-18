import SwiftUI
import AVFoundation

let sunflower = Color(red:1,green:201/255,blue:0)
struct Mascot:View {
    let size:CGFloat
    var fixed:String? = nil
    @AppStorage("mascot") private var selection="Mascot"
    static let names=["Mascot","Star","Orange"]
    static let heads=Dictionary(uniqueKeysWithValues:names.map{ ($0,NSImage(contentsOf:Bundle.main.url(forResource:$0,withExtension:"png")!)!) })
    var body:some View {
        Image(nsImage:Self.heads[fixed ?? selection] ?? Self.heads["Mascot"]!).resizable().interpolation(.high).scaledToFit()
            .frame(width:size,height:size)
            .accessibilityHidden(true)
    }
}
struct Brand: View {
    var body:some View {Mascot(size:37)}
}
struct Tile<Content:View>:View {
    @ViewBuilder var content:Content
    @Environment(\.colorScheme) var scheme
    var body:some View {
        VStack(alignment:.leading,spacing:12){content}.frame(maxWidth:.infinity,alignment:.leading)
        .padding(16).background(scheme == .light ? Color.white : Color.white.opacity(0.045),in:RoundedRectangle(cornerRadius:15))
        .overlay(RoundedRectangle(cornerRadius:15).stroke(Color.primary.opacity(0.09),lineWidth:1))
    }
}
struct StudioView:View {
    @ObservedObject var s:Studio
    @AppStorage("mascot") private var selection="Mascot"
    @Environment(\.colorScheme) var scheme
    private var accentInk:Color {scheme == .dark ? sunflower : Color(red:0.51,green:0.33,blue:0.075)}
    var body:some View {
        HStack(spacing:0){
            VStack(alignment:.leading,spacing:4){
                HStack(spacing:4){Brand();Text("Mana").font(.system(size:18,weight:.heavy,design:.rounded)).tracking(-0.6)}
                    .padding(.bottom,22).padding(.leading,6)
                ForEach(Page.allCases,id:\.self){page in
                    Button{ s.page=page } label:{
                        HStack(spacing:9){
                            Image(systemName:page.icon).frame(width:20).foregroundStyle(s.page == page ? accentInk : .secondary)
                            Text(page.rawValue).font(.system(size:13,weight:s.page == page ? .semibold:.regular))
                            Spacer()
                        }.padding(10).contentShape(Rectangle())
                    }.buttonStyle(.plain).background(s.page == page ? sunflower.opacity(scheme == .light ? 0.26:0.13):Color.clear,in:RoundedRectangle(cornerRadius:9))
                }
                Spacer()
                HStack(spacing:7){
                    Circle().fill(s.phase == .idle ? Color.green:accentInk).frame(width:7,height:7)
                    Text(s.status).font(.system(size:12,weight:.medium))
                }.padding(.leading,9)
                Text("On this Mac · English").font(.caption).foregroundStyle(.secondary).padding(.leading,9)
            }.padding(.horizontal,13).padding(.top,48).padding(.bottom,20).frame(width:182)
            .background(scheme == .light ? Color(red:0.945,green:0.942,blue:0.956) : Color(white:0.108))
            Divider()
            VStack(alignment:.leading,spacing:19){
                HStack {
                    Text(s.page.rawValue).font(.system(size:23,weight:.semibold))
                    Spacer()
                    if s.phase == .failed { Button("Retry"){s.startEngine()} }
                    else if s.page == .recent {
                        if !s.history.isEmpty {Button("Clear"){s.clear()}.buttonStyle(.plain).foregroundStyle(.secondary)}
                    } else if s.page == .home {
                        Picker("Style",selection:$s.mode){
                            ForEach(Mode.allCases,id:\.self){m in Text(m.rawValue).tag(m)}
                        }.labelsHidden().pickerStyle(.segmented).frame(width:250).disabled(s.taking || s.phase == .recording)
                    }
                }
                ScrollView {
                    VStack(alignment:.leading,spacing:15){
                        switch s.page {case .home:home;case .recent:recent;case .preferences:settings}
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,10)
                }.scrollIndicators(.never)
            }.padding(.horizontal,26).padding(.top,47).padding(.bottom,10)
            .background(scheme == .light ? Color(red:0.985,green:0.981,blue:0.994):Color(white:0.14))
        }.frame(minWidth:770,minHeight:580).ignoresSafeArea().tint(accentInk)
    }
    @ViewBuilder var home:some View {
        HStack(spacing:6){
        VStack(alignment:.leading,spacing:13){
            HStack(spacing:8){
                ForEach(s.shortcut.symbols,id:\.self){symbol in
                    Text(symbol).font(.system(size:18,weight:.medium,design:.rounded))
                        .padding(.horizontal,16).frame(height:47)
                        .background(.background,in:RoundedRectangle(cornerRadius:11))
                        .overlay(RoundedRectangle(cornerRadius:11).stroke(Color.primary.opacity(0.10)))
                        .shadow(color:.black.opacity(0.13),radius:0,y:s.phase == .recording ? 0:3)
                        .offset(y:s.phase == .recording ? 3:0)
                }
            }
            Text(s.phase == .recording ? (s.held ? "Release to finish   ·   \(s.elapsed)s":"Listening   ·   \(s.elapsed)s") : s.phase == .thinking ? s.status : "Hold both keys to speak").font(.system(size:18,weight:.semibold,design:.rounded))
            Text(s.phase == .recording ? "Press Esc to cancel." : !s.automatic ? "Release to see your text here." : s.trusted ? "Release to type at your cursor." : "Enable Accessibility to type at your cursor.").foregroundStyle(.secondary)
        }
        Spacer(minLength:8)
        Mascot(size:132)
        }.frame(maxWidth:.infinity).padding(.horizontal,23).padding(.vertical,14)
        .background(LinearGradient(colors:[sunflower.opacity(scheme == .light ? 0.27:0.15),sunflower.opacity(0.06)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:18))
        if s.mic != .authorized || (!s.trusted && s.automatic) {
            Tile{
                if s.mic != .authorized {permission("mic","Microphone","Record when you hold the shortcut.",s.mic == .notDetermined ? "Allow":"Open Settings",s.askMic)}
                if s.mic != .authorized && !s.trusted && s.automatic {Divider()}
                if !s.trusted && s.automatic {permission("cursorarrow","Accessibility","Turn on Mana in System Settings.","Enable",s.askAX)}
            }
        }
        if let entry=s.history.first { result(entry) }
        else {
            Tile{
                HStack {
                    Text("Try a sample").font(.headline)
                    Spacer()
                    Text("No microphone needed").font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing:12){
                    ForEach(Array(["I love this",FileManager.default.fileExists(atPath:(Bundle.main.object(forInfoDictionaryKey:"ManaHome") as? String ?? "")+"/examples/swarm1.wav") ? "Swarm it":"We lost him","We won"].enumerated()),id:\.offset){i,title in
                        Button {s.example(UInt8(i+1))} label:{
                            Label(title,systemImage:"waveform").padding(.vertical,4)
                        }.disabled(!s.canStart)
                    }
                }
            }
        }
        if s.mic == .authorized {
            HStack{
                Button {s.toggle()} label:{
                    Label(s.phase == .recording ? "Stop":"Record",systemImage:s.phase == .recording ? "stop.fill":"mic.fill")
                }.disabled(!s.canStart && s.phase != .recording)
                Text("Up to 20 seconds per take").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    func permission(_ icon:String,_ title:String,_ subtitle:String,_ button:String,_ run:@escaping ()->Void)->some View {
        HStack(spacing:12){
            Image(systemName:icon).font(.system(size:16,weight:.medium)).frame(width:26).foregroundStyle(accentInk)
            VStack(alignment:.leading,spacing:3){
                Text(title).font(.headline)
                Text(subtitle).font(.system(size:12)).foregroundStyle(.secondary)
            }
            Spacer()
            Button(button,action:run).controlSize(.large)
        }
    }
    func result(_ entry:Entry)->some View {
        let preview=s.text(entry.reply,face:entry.chosen)
        return Tile {
            HStack {
                Text(entry.sample ? "Sample":"Last dictation").font(.headline)
                Spacer()
                Button(s.message=="Copied" ? "Copied":"Copy"){s.copy(preview)}
                Button{ s.history.removeAll { $0.id == entry.id } }label:{Image(systemName:"xmark")}.buttonStyle(.plain).help("Remove this dictation")
            }
            Text(preview).font(.system(size:19)).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
            if s.mode == .expressive, let list=entry.reply.choices,!list.isEmpty {
                ScrollView(.horizontal,showsIndicators:false){
                    HStack{
                        Button("None"){s.choose("")}
                        ForEach(list,id:\.face){item in
                            Button(item.face){s.choose(item.face)}.help(item.meaning)
                                .tint(entry.chosen==item.face ? accentInk:.secondary)
                        }
                    }.padding(.vertical,3)
                }
            }
            if entry.reply.degraded == true { Text("Expression model unavailable. Your words are ready.").font(.caption) }
            if entry.sample {Button("Try another sample"){s.example(entry.reply.raw?.lowercased().contains("love")==true ? 2 : (entry.reply.raw?.lowercased().contains("won") != true ? 3:1))}.disabled(!s.canStart).buttonStyle(.link)}
        }
    }
    @ViewBuilder var recent:some View {
        Text("Up to 20 dictations stay in memory until you quit. Audio is discarded.").foregroundStyle(.secondary)
        if s.history.isEmpty {
            ContentUnavailableView("No dictations yet",systemImage:"waveform",description:Text("Your recent text will appear here.")).padding(.top,75)
        } else {
            ForEach(s.history){entry in
                Tile{
                    HStack{
                        Text(entry.when,style:.time).foregroundStyle(.secondary)
                        if entry.sample {Text("Sample").foregroundStyle(.secondary)}
                        Spacer()
                        Button("Copy"){s.copy(entry.text)}
                        Button{ s.history.removeAll{$0.id == entry.id} }label:{ Image(systemName:"trash") }.buttonStyle(.plain).help("Remove")
                    }
                    Text(entry.text).textSelection(.enabled)
                }
            }
        }
    }
    var settings:some View {
        VStack(alignment:.leading,spacing:16){
            Tile{
                HStack {
                    Text("App mascot")
                    Spacer()
                    ForEach(Mascot.names,id:\.self){ name in
                        Button{selection=name} label:{
                            Mascot(size:34,fixed:name).padding(4)
                                .background(selection==name ? accentInk.opacity(0.22):Color.clear,in:RoundedRectangle(cornerRadius:11))
                        }.buttonStyle(.plain).help(name=="Mascot" ? "Mana":name)
                    }
                }
                Divider()
                Picker("Hold to talk",selection:$s.shortcut){
                    ForEach(KeyMode.allCases,id:\.self){k in Text(k.rawValue).tag(k)}
                }.disabled(s.phase == .recording)
                Divider()
                Toggle("Show the floating widget when idle",isOn:$s.widget)
                Divider()
                Toggle("Insert automatically at the cursor",isOn:$s.automatic)
                Divider()
                Toggle(isOn:$s.preRoll) {
                    Text("Keep microphone warm")
                    Text("Keeps the mic on between takes. Includes the last 0.45 seconds before the shortcut.").font(.caption).foregroundStyle(.secondary)
                }.disabled(s.phase == .recording || s.mic != .authorized)
            }.toggleStyle(.switch)
            Tile{
                HStack{ Text("Microphone");Spacer();if s.mic == .authorized {Text("Allowed").foregroundStyle(.secondary)} else {Button("Allow"){s.askMic()}} }
                Divider()
                HStack{ Text("Accessibility");Spacer();if s.trusted {Text("Allowed").foregroundStyle(.secondary)} else {Button("Enable"){s.askAX()}} }
            }
            Text("Control + Option is also used by VoiceOver. Choose another shortcut above if needed.").font(.callout).foregroundStyle(.secondary)
            Text("ProWhistress · Qwen 0.8B · 5,000 kaomojis").foregroundStyle(.secondary).font(.caption)
            Button("Quit Mana"){NSApp.terminate(nil)}
        }
    }
}
