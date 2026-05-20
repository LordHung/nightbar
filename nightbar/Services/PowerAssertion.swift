import Foundation
import IOKit.pwr_mgt

/// Holds an IOKit power assertion to prevent display sleep ("caffeinate").
/// Idempotent — calling activate/release multiple times is safe.
final class PowerAssertion {
    private var assertionID: IOPMAssertionID = 0
    private var held = false

    var isHeld: Bool { held }

    func activate(reason: String = "nightbar Night Shift active") {
        guard !held else { return }
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypeNoDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &assertionID
        )
        held = (result == kIOReturnSuccess)
    }

    func release() {
        guard held else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        held = false
    }

    deinit { release() }
}
