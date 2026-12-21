import ApplicationServices
import CoreGraphics
import Foundation

/// Small, defensive wrappers around the C Accessibility API.

func axCopyAttribute(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
    var value: CFTypeRef?
    let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
    return error == .success ? value : nil
}

func axString(_ element: AXUIElement, _ attribute: String) -> String? {
    guard let value = axCopyAttribute(element, attribute) else { return nil }
    if let string = value as? String { return string }
    if let number = value as? NSNumber { return number.stringValue }
    return nil
}

func axElement(from value: CFTypeRef?) -> AXUIElement? {
    guard let value else { return nil }
    guard CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return unsafeBitCast(value, to: AXUIElement.self)
}

func axElement(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
    axElement(from: axCopyAttribute(element, attribute))
}

func axChildren(_ element: AXUIElement) -> [AXUIElement] {
    guard let value = axCopyAttribute(element, "AXChildren") else { return [] }
    if let children = value as? [AXUIElement] {
        return children
    }
    return []
}

func axFrame(_ element: AXUIElement) -> CGRect? {
    guard let origin = axPoint(element, "AXPosition") else { return nil }
    guard let size = axSize(element, "AXSize") else { return nil }
    return CGRect(origin: origin, size: size)
}

private func axPoint(_ element: AXUIElement, _ attribute: String) -> CGPoint? {
    guard let value = copyAXValue(element, attribute) else { return nil }
    var point = CGPoint.zero
    guard AXValueGetValue(value, .cgPoint, &point) else { return nil }
    return point
}

private func axSize(_ element: AXUIElement, _ attribute: String) -> CGSize? {
    guard let value = copyAXValue(element, attribute) else { return nil }
    var size = CGSize.zero
    guard AXValueGetValue(value, .cgSize, &size) else { return nil }
    return size
}

private func copyAXValue(_ element: AXUIElement, _ attribute: String) -> AXValue? {
    guard let raw = axCopyAttribute(element, attribute) else { return nil }
    guard CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
    return unsafeBitCast(raw, to: AXValue.self)
}
