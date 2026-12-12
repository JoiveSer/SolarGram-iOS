import Foundation

/// The address a link preview is asked for. Some sites show little or nothing in a preview, and their mirrors show the photo or the video.
/// Only the preview changes: the link in the text of the message stays as it was written.
public func solarImprovedPreviewUrl(_ url: String) -> String {
    guard SolarSettingsStore.shared.snapshot.improveLinkPreviews else {
        return url
    }
    let fullUrl = url.contains("://") ? url : "https://\(url)"
    guard var components = URLComponents(string: fullUrl), components.user == nil, let scheme = components.scheme?.lowercased(), scheme == "https" || scheme == "http", let host = components.host?.lowercased() else {
        return url
    }
    switch host {
    case "twitter.com", "x.com":
        components.host = "fixupx.com"
    case "reddit.com", "www.reddit.com":
        components.host = "vxreddit.com"
    case "instagram.com", "www.instagram.com":
        components.host = "kkclip.com"
    case "pixiv.net", "www.pixiv.net":
        components.host = "phixiv.net"
    default:
        let tiktokHost = "tiktok.com"
        guard host == tiktokHost || host.hasSuffix(".\(tiktokHost)") else {
            return url
        }
        components.host = String(host.dropLast(tiktokHost.count)) + "kktiktok.com"
    }
    return components.string ?? url
}
