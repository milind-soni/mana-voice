import AppKit
import Carbon

struct Destination {
    let pid: pid_t
    private let field: AXUIElement?
    private let window: AXUIElement?
    private let unicode: Bool
    private let input: [UInt32]
    private static var warming = [pid_t:TimeInterval]()
    private static var now: TimeInterval {ProcessInfo.processInfo.systemUptime}
    private static var inputCounts: [UInt32] {
        [CGEventType.leftMouseDown,.rightMouseDown,.otherMouseDown,.keyDown].map {
            CGEventSource.counterForEventType(.combinedSessionState,eventType:$0)
        }
    }
    private static func webEditor(_ app:NSRunningApplication) -> Bool {
        ["com.openai.codex","com.github.Electron"].contains(app.bundleIdentifier ?? "")
    }
    static func prepare(_ app:NSRunningApplication) {
        guard webEditor(app),AXIsProcessTrusted() else {return}
        let pid=app.processIdentifier
        warming=warming.filter{$0.value > now}
        guard warming[pid]==nil else {return}
        let ax=AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(ax,0.2)
        // Electron 43 debounces AXManualAccessibility for two seconds.
        if attribute(ax,"AXManualAccessibility") as? Bool != true,
           AXUIElementSetAttributeValue(ax,"AXManualAccessibility" as CFString,kCFBooleanTrue) == .success {
            warming[pid]=now+3
        }
    }
    private static func element(_ app:AXUIElement,_ key:String) -> AXUIElement? {
        guard let value=attribute(app,key),CFGetTypeID(value)==AXUIElementGetTypeID() else {return nil}
        return (value as! AXUIElement)
    }

    private static func attribute(_ item: AXUIElement, _ name: String) -> CFTypeRef? {
        var object: CFTypeRef?
        guard AXUIElementCopyAttributeValue(item,name as CFString,&object) == .success else { return nil }
        return object
    }

    static func current() -> Destination? {
        guard let target = NSWorkspace.shared.frontmostApplication,
              target.processIdentifier != getpid(), AXIsProcessTrusted() else { return nil }
        prepare(target)
        return focused(in:target.processIdentifier,unicode:webEditor(target))
    }

    static func focused(in pid: pid_t,unicode:Bool=false) -> Destination? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        let active=element(app,kAXFocusedUIElementAttribute)
        let window=unicode ? element(app,kAXFocusedWindowAttribute) : nil
        let pending=unicode && window != nil && (warming[pid] ?? 0)>now
        let placeholder=active.map{["AXWindow","AXWebArea"].contains(attribute($0,kAXRoleAttribute) as? String ?? "")} ?? true
        guard active != nil || pending else {return nil}
        return Destination(pid:pid,field:pending && placeholder ? nil : active,window:window,
                           unicode:unicode,input:pending && placeholder ? inputCounts : [])
    }

    var secure: Bool {
        if IsSecureEventInputEnabled() {return true}
        guard let field else {return false}
        return Self.attribute(field,kAXSubroleAttribute) as? String == "AXSecureTextField"
    }

    private var editable: Bool {
        guard let field, Self.attribute(field,kAXEnabledAttribute) as? Bool != false,
              let role = Self.attribute(field,kAXRoleAttribute) as? String else {return false}
        let editable = Self.attribute(field,"AXEditable") as? Bool
        if let editable {return editable}
        var writable:DarwinBoolean=false
        if AXUIElementIsAttributeSettable(field,kAXSelectedTextAttribute as CFString,&writable) == .success && writable.boolValue {return true}
        return ["AXTextField","AXTextArea","AXComboBox","AXSearchField"].contains(role)
            && Self.attribute(field,kAXSelectedTextRangeAttribute) != nil
    }

    enum Result { case inserted, waiting, unavailable }
    private func matches(_ next:Destination) -> Bool {
        guard pid==next.pid else {return false}
        if let window {
            guard let other=next.window, CFEqual(window,other) else {return false}
        }
        if let field {return next.field.map{CFEqual(field,$0)} ?? false}
        return window != nil && input==Self.inputCounts
    }
    func insert(_ text:String,current:() -> Destination? = Destination.current) -> Bool {
        attempt(text,current:current) == .inserted
    }
    func attempt(_ text:String,current:() -> Destination? = Destination.current) -> Result {
        guard !text.isEmpty,let dest=current(),matches(dest),!dest.secure else {return .unavailable}
        guard let field=dest.field else {return .waiting}
        guard dest.editable else {return .unavailable}
        if !unicode {
            let result=AXUIElementSetAttributeValue(field,kAXSelectedTextAttribute as CFString,text as CFString)
            if result == .success {return .inserted}
            guard result == .attributeUnsupported || result == .notImplemented || result == .illegalArgument else {return .unavailable}
        }
        guard CGEventSource.flagsState(.combinedSessionState).intersection([.maskControl,.maskCommand,.maskAlternate]).isEmpty else {return .waiting}
        guard let events=Self.typingEvents(text),let latest=current(),dest.matches(latest),!latest.secure,latest.editable else {return .unavailable}
        for event in events { event.postToPid(pid) }
        return .inserted
    }

    static func typingEvents(_ text:String) -> [CGEvent]? {
        var events=[CGEvent]()
        var units=[UniChar]()
        func emit() -> Bool {
            guard let down=CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(kVK_Space),keyDown:true),
                  let up=CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(kVK_Space),keyDown:false) else {return false}
            for event in [down,up] {
                event.flags=[]
                event.keyboardSetUnicodeString(stringLength:units.count,unicodeString:units)
                events.append(event)
            }
            units.removeAll(keepingCapacity:true)
            return true
        }
        for character in text {
            let next=String(character).utf16
            guard next.count <= 20 else {return nil}
            if units.count+next.count > 20 && !emit() {return nil}
            units.append(contentsOf:next)
        }
        if !units.isEmpty && !emit() {return nil}
        return events
    }
}
