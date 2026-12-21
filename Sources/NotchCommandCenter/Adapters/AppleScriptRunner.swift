import Foundation

final class AppleScriptRunner {
    func run(_ source: String) -> String? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let output = script.executeAndReturnError(&error)
        if error != nil {
            return nil
        }
        return output.stringValue
    }
}
