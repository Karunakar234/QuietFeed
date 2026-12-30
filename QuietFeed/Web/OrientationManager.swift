#if os(iOS)
import UIKit

/// The only code that changes interface orientation (QF-PLAYER-001). It owns the mask the app delegate
/// returns from `application(_:supportedInterfaceOrientationsFor:)`, asks the root controller to
/// re-read it, then requests the geometry. No KVC on UIDevice.
///
/// iPad never forces rotation: its mask is always every orientation, and requests are refused.
@MainActor
final class OrientationManager {
    static let shared = OrientationManager()

    /// The Info.plist orientations, per idiom. Normal browsing always returns to these.
    static var defaultMask: UIInterfaceOrientationMask {
        UIDevice.current.userInterfaceIdiom == .phone ? .allButUpsideDown : .all
    }

    private(set) var mask: UIInterfaceOrientationMask = OrientationManager.defaultMask
    private(set) var policy = RotationPolicy()

    var forcesRotation: Bool {
        UIDevice.current.userInterfaceIdiom == .phone && !ProcessInfo.processInfo.isiOSAppOnMac
    }

    private var observers = 0

    /// Starts physical orientation reports; balanced by `stopObserving`.
    func startObserving() {
        if observers == 0 { UIDevice.current.beginGeneratingDeviceOrientationNotifications() }
        observers += 1
    }

    func stopObserving() {
        guard observers > 0 else { return }
        observers -= 1
        if observers == 0 { UIDevice.current.endGeneratingDeviceOrientationNotifications() }
    }

    /// Face up, face down, upside down and unknown say nothing about portrait or landscape.
    static func interfaceOrientation(for device: UIDeviceOrientation) -> InterfaceOrientation? {
        switch device {
        case .portrait: .portrait
        case .landscapeLeft, .landscapeRight: .landscape
        default: nil
        }
    }

    /// A physical change filtered through the manual-change policy. Once the phone matches a manual
    /// change, a temporary lock that only existed to hold that change is released.
    func physicalChange(_ device: UIDeviceOrientation, holding mode: PlayerMode,
                        in scene: UIWindowScene?) -> InterfaceOrientation? {
        guard forcesRotation, let orientation = Self.interfaceOrientation(for: device) else { return nil }
        let wasAwaiting = policy.awaiting != nil
        let result = policy.physical(orientation)
        if wasAwaiting, policy.awaiting == nil, RotationPolicy.requiredOrientation(for: mode) == nil, let scene {
            apply(Self.defaultMask, in: scene)
        }
        return result
    }

    /// Locks the interface to `target`. `manual` marks a button or swipe: the phone's position is then
    /// ignored until it matches. Calls `failed` on the main actor if the system refuses.
    func lock(_ target: InterfaceOrientation, manual: Bool, physical: UIDeviceOrientation,
              in scene: UIWindowScene, failed: @escaping @MainActor () -> Void) {
        guard forcesRotation else { failed(); return }
        // A phone already held that way has nothing to wait for.
        if manual, Self.interfaceOrientation(for: physical) != target {
            policy.manualChange(to: target)
        } else {
            policy.clear()
        }
        let targetMask: UIInterfaceOrientationMask = target == .landscape ? .landscape : .portrait
        apply(targetMask, in: scene)
        if scene.effectiveGeometry.interfaceOrientation.matches(target) { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: targetMask)) { error in
            #if DEBUG
            print("[QF-ROTATION] geometry request refused: \((error as NSError).code)")
            #endif
            Task { @MainActor in
                // Back to the normal mask so the app is never stuck; the caller stays usable in portrait.
                self.policy.clear()
                self.apply(Self.defaultMask, in: scene)
                failed()
            }
        }
    }

    /// Leaves the player: back to portrait, then normal rotation. If the phone is held sideways the
    /// portrait lock stays only until the phone is upright, so the app does not spin straight back.
    func restore(in scene: UIWindowScene?, physical: UIDeviceOrientation) {
        guard forcesRotation, let scene else {
            policy.clear()
            mask = Self.defaultMask
            return
        }
        let interface = scene.effectiveGeometry.interfaceOrientation
        let upright = Self.interfaceOrientation(for: physical) != .landscape
        if upright {
            policy.clear()
            apply(Self.defaultMask, in: scene)
        } else {
            policy.manualChange(to: .portrait)
            apply(.portrait, in: scene)
        }
        guard interface.isLandscape else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { _ in
            #if DEBUG
            print("[QF-ROTATION] portrait restore refused")
            #endif
        }
    }

    private func apply(_ newMask: UIInterfaceOrientationMask, in scene: UIWindowScene) {
        guard newMask != mask else { return }
        mask = newMask
        for window in scene.windows {
            window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
    }
}

private extension UIInterfaceOrientation {
    func matches(_ orientation: InterfaceOrientation) -> Bool {
        orientation == .landscape ? isLandscape : isPortrait
    }
}
#endif
