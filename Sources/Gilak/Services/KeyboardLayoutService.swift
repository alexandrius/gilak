import Carbon
import Foundation
import GilakCore

/// Reads and changes the selected macOS keyboard input source through Carbon TIS.
final class KeyboardLayoutService {
    static let selectedSourceDidChangeNotification = Notification.Name(
        rawValue: kTISNotifySelectedKeyboardInputSourceChanged as String
    )

    /// All enabled, select-capable keyboard input sources, sorted by name.
    func availableSources() -> [InputSource] {
        let filter = [kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] else {
            return []
        }

        var seen = Set<String>()
        var sources: [InputSource] = []
        for source in list {
            guard let id = Self.sourceID(of: source), !seen.contains(id) else { continue }
            guard Self.boolProperty(source, kTISPropertyInputSourceIsEnabled),
                  Self.boolProperty(source, kTISPropertyInputSourceIsSelectCapable) else { continue }
            seen.insert(id)
            sources.append(Self.describe(source, id: id))
        }
        sources.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return sources
    }

    /// The input source that is currently selected system-wide.
    func currentSource() -> InputSource? {
        guard let unmanaged = TISCopyCurrentKeyboardInputSource() else { return nil }
        let current = unmanaged.takeRetainedValue()
        guard let id = Self.sourceID(of: current) else { return nil }
        return Self.describe(current, id: id)
    }

    /// Select an enabled input source by identifier.
    @discardableResult
    func select(id: String) -> Bool {
        let filter = [kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] else {
            return false
        }
        guard let source = list.first(where: { source in
            Self.sourceID(of: source) == id
                && Self.boolProperty(source, kTISPropertyInputSourceIsEnabled)
                && Self.boolProperty(source, kTISPropertyInputSourceIsSelectCapable)
        }) else {
            return false
        }
        return TISSelectInputSource(source) == noErr
    }

    // MARK: - TIS property helpers

    private static func describe(_ source: TISInputSource, id: String) -> InputSource {
        let name = (property(source, kTISPropertyLocalizedName) as? String) ?? id
        let languages = (property(source, kTISPropertyInputSourceLanguages) as? [String]) ?? []
        return InputSource(id: id, name: name, languages: languages)
    }

    private static func sourceID(of source: TISInputSource) -> String? {
        property(source, kTISPropertyInputSourceID) as? String
    }

    private static func boolProperty(_ source: TISInputSource, _ key: CFString) -> Bool {
        guard let value = property(source, key) else { return false }
        if let boolean = value as? Bool { return boolean }
        if let number = value as? NSNumber { return number.boolValue }
        return false
    }

    private static func property(_ source: TISInputSource, _ key: CFString) -> AnyObject? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue()
    }
}
