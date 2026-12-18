import AppKit
let mascot=NSImage(contentsOfFile:"assets/Mascot.png")!
let path="build/AppIcon.iconset"
try FileManager.default.createDirectory(atPath:path, withIntermediateDirectories:true)
for s in [16,32,128,256,512] {
 for mult in [1,2] {
    let n = s*mult
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let g=NSGraphicsContext(bitmapImageRep:rep)!
    NSGraphicsContext.current=g
    g.cgContext.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
    let tile=NSBezierPath(roundedRect:NSRect(x:90,y:90,width:844,height:844),xRadius:190,yRadius:190)
    NSGraphicsContext.saveGraphicsState()
    let shadow=NSShadow()
    shadow.shadowOffset=NSSize(width:0,height:-16);shadow.shadowBlurRadius=30;shadow.shadowColor=NSColor.black.withAlphaComponent(0.2);shadow.set()
    NSColor.white.setFill();tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting:NSColor(srgbRed:1,green:1,blue:1,alpha:1),ending:NSColor(srgbRed:0.98,green:0.97,blue:0.94,alpha:1))!.draw(in:tile,angle:-75)
    g.imageInterpolation = .high
    mascot.draw(in:NSRect(x:114,y:116,width:796,height:796),from:.zero,operation:.sourceOver,fraction:1)
    let name="icon_\(s)x\(s)"+(mult==2 ? "@2x":"")+".png"
    try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path+"/"+name))
 }
}
