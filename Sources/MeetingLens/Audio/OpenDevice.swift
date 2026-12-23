/// A device that is being listened to.
protocol OpenDevice: Sendable {
    /// False when another device has taken its place, or when it has to be opened in another way.
    var isCurrent: Bool { get }
    /// Whether it should be passing on sound right now, if only silence.
    var shouldDeliver: Bool { get }
    /// False when macOS passes on silence because the person has not allowed more.
    var isAllowed: Bool { get }
    func close()
}
