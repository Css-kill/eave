import Testing

/// Holds the suites that send mouse events to a real panel, one at a time:
/// an event sent to one panel breaks off a drag under way in another.
@Suite("Mouse driven", .serialized)
enum MouseDrivenTests {}
