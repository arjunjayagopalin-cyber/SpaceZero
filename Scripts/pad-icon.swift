import AppKit
import Foundation

guard CommandLine.arguments.count == 3,
      let source = NSImage(contentsOfFile: CommandLine.arguments[1]) else {
    fputs("usage: pad-icon.swift <input.png> <output.png>\n", stderr)
    exit(2)
}

let canvas: CGFloat = 1024
let inset: CGFloat = 100
let target = NSRect(x: inset, y: inset, width: canvas - inset * 2, height: canvas - inset * 2)

let image = NSImage(size: NSSize(width: canvas, height: canvas))
image.lockFocus()
NSColor.clear.setFill()
NSRect(x: 0, y: 0, width: canvas, height: canvas).fill(using: .copy)
source.draw(in: target, from: .zero, operation: .sourceOver, fraction: 1)
image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fputs("unable to encode icon\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
