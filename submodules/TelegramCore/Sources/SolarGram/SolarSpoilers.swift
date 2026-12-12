import Foundation
import Postbox

private func hasClosedMediaSpoiler(_ attributes: [MessageAttribute]) -> Bool {
    return attributes.contains(where: { $0 is MediaSpoilerMessageAttribute }) && !SolarSettingsStore.shared.opensSpoilers
}

public extension Message {
    /// Whether the photo or video is to be covered. Never with the setting that opens spoilers.
    var solarHasClosedMediaSpoiler: Bool {
        return hasClosedMediaSpoiler(self.attributes)
    }
}

public extension EngineMessage {
    var solarHasClosedMediaSpoiler: Bool {
        return hasClosedMediaSpoiler(self.attributes)
    }
}
