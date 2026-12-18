import AppKit

let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let window=NSWindow(contentRect:NSRect(x:-7000,y:-7000,width:400,height:120),styleMask:.titled,backing:.buffered,defer:false)
let editor=NSTextView(frame:NSRect(x:0,y:0,width:400,height:65))
let password=NSSecureTextField(frame:NSRect(x:0,y:70,width:220,height:30))
let other=NSTextField(frame:NSRect(x:230,y:70,width:150,height:30))
for view:NSView in [editor,password,other] { window.contentView!.addSubview(view) }
let original="Hello 🌟 old text."
let phrase="SWARM IT! Let's cook 👩🏽‍🍳 (╥﹏╥)"
editor.string=original
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(editor)
func current() -> Destination? { Destination.focused(in:getpid()) }
let clipboard=NSPasteboard.general.changeCount

DispatchQueue.main.asyncAfter(deadline:.now()+0.25) {
    editor.setSelectedRange((original as NSString).range(of:"old"))
    guard let target=current() else {fatalError("Missing test editor")}
    precondition(target.insert(phrase,current:current))
    precondition(editor.string=="Hello 🌟 "+phrase+" text.",editor.string)
    editor.setSelectedRange(NSRange(location:0,length:0))
    precondition(target.insert("Start ",current:current))
    precondition(editor.string=="Start Hello 🌟 "+phrase+" text.")
    precondition(!target.insert("lost focus",current:{nil}))
    window.makeFirstResponder(other)
    precondition(!target.insert("wrong field",current:current))
    precondition(other.stringValue.isEmpty)
    window.makeFirstResponder(password)
    guard let secure=current() else {fatalError("Missing secure test field")}
    precondition(secure.secure && !secure.insert("secret",current:current))
    precondition(password.stringValue.isEmpty)
    window.makeFirstResponder(editor)
    editor.string=""
    guard let events=Destination.typingEvents(phrase) else {fatalError("Missing Unicode events")}
    for event in events {
        guard let keystroke=NSEvent(cgEvent:event) else {fatalError("Missing native event")}
        window.sendEvent(keystroke)
    }
    precondition(editor.string==phrase,"Incorrect Unicode text: "+editor.string)
    precondition(NSPasteboard.general.changeCount==clipboard)
    print("Passed selection replacement, cursor insertion, focus changes, secure field, Unicode typing and clipboard check")
    exit(0)
}
app.run()
