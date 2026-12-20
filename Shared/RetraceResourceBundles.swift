import Foundation

/// SwiftPM generates `Bundle.module` accessors that only resolve the resource
/// bundle from the .app root or the original build machine's scratch path, so
/// an app packaged on another machine traps on first access. Resolve the same
/// bundles from the packaged app layout (Contents/Resources) instead, with
/// legacy candidates kept for development runners.
public enum RetraceResources {
    private final class BundleMarker {}

    public static func bundle(named name: String) -> Bundle {
        let candidates = [
            Bundle.main.resourceURL,
            Bundle(for: BundleMarker.self).resourceURL,
            Bundle.main.bundleURL,
        ]
        for candidate in candidates.compactMap({ $0 }) {
            if let bundle = Bundle(url: candidate.appendingPathComponent("\(name).bundle")) {
                return bundle
            }
        }
        // Packaged lookup failed: fall back to the main bundle so surfaced .lproj
        // tables and main-bundle assets keep resolving instead of trapping.
        return .main
    }
}

extension Bundle {
    /// Resource bundle for the UI target (Retrace_Retrace.bundle).
    public static var retraceUI: Bundle { RetraceResources.bundle(named: "Retrace_Retrace") }

    /// Resource bundle for the Search target (Retrace_Search.bundle).
    public static var retraceSearch: Bundle { RetraceResources.bundle(named: "Retrace_Search") }
}
