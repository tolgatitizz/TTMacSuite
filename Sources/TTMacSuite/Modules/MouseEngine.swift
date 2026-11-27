import Cocoa
import ApplicationServices

/// Harici farelerde ters kaydırma ve ivmesiz (sabit satır) kaydırma.
/// Trackpad ve Magic Mouse gibi sürekli (continuous) kaydırma olaylarına dokunmaz.
final class MouseEngine {
    static let shared = MouseEngine()

    var reverse = true
    var linear = true
    /// Bir tekerlek çentiğinde kaydırılacak satır sayısı.
    var lines: Int64 = 3
    /// Piksel tabanlı kaydırma okuyan uygulamalar için satır başına nokta.
    private let pointsPerLine: Int64 = 10

    private lazy var tap = EventTap(types: [.scrollWheel]) { [weak self] _, event in
        self?.handle(event) ?? event
    }

    var isRunning: Bool { tap.isRunning }

    @discardableResult func start() -> Bool { tap.start() }
    func stop() { tap.stop() }

    private func handle(_ event: CGEvent) -> CGEvent {
        // 0 = klasik fare tekerleği (harici fare). 1 = trackpad / Magic Mouse.
        guard event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 else { return event }

        let delta = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        guard delta != 0 else { return event }

        var sign: Int64 = delta > 0 ? 1 : -1
        if reverse { sign = -sign }

        if linear {
            let value = sign * lines
            event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: value)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: Double(value))
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: value * pointsPerLine)
        } else if reverse {
            event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: -delta)
            let fixed = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: -fixed)
            let point = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: -point)
        }
        return event
    }
}
