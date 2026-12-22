import Foundation
import IOKit.pwr_mgt

final class AwakeService {
    private var assertionID: IOPMAssertionID = 0
    private(set) var isActive: Bool = false

    @discardableResult
    func activate(mode: AwakeMode, reason: String = "MacPulse Keep-Awake aktif") -> Bool {
        deactivate()

        let assertionType: CFString = (mode == .displayAndSystem)
            ? kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString
            : kIOPMAssertionTypePreventUserIdleSystemSleep as CFString

        var newID: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            assertionType,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &newID
        )

        if status == kIOReturnSuccess {
            assertionID = newID
            isActive = true
            return true
        }
        return false
    }

    func deactivate() {
        if isActive && assertionID != 0 {
            IOPMAssertionRelease(assertionID)
        }
        assertionID = 0
        isActive = false
    }

    deinit {
        deactivate()
    }
}
