import Foundation
import Postbox
import SwiftSignalKit

/// The second thing the emergency PIN can do: erase what SolarGram has collected on this device and close the app.
/// Nothing is sent to the server, and the accounts stay signed in.
public final class SolarDuressEraser: @unchecked Sendable {
    public static let shared = SolarDuressEraser()

    private final class WeakPostbox {
        weak var value: Postbox?

        init(_ value: Postbox) {
            self.value = value
        }
    }

    private let lock = NSLock()
    private var postboxes: [WeakPostbox] = []
    private var isErasing = false

    private init() {
    }

    func register(postbox: Postbox) {
        self.lock.lock()
        self.postboxes.removeAll(where: { $0.value == nil || $0.value === postbox })
        self.postboxes.append(WeakPostbox(postbox))
        self.lock.unlock()
    }

    /// Call only for a code that the lock screen has rejected as the real passcode and that `SolarDuressSecurity.matchedAction` has recognized.
    public func eraseAndExit() {
        self.lock.lock()
        guard !self.isErasing else {
            self.lock.unlock()
            return
        }
        self.isErasing = true
        let postboxes = self.postboxes.compactMap { $0.value }
        self.lock.unlock()

        let refs = SolarMessageVault.shared.eraseEverything()
        SolarActivityRadarStore.shared.clear()
        SolarReadMarkStore.shared.clearAll()
        SolarLastSeenStore.shared.clearAll()
        SolarRecentChatsStore.shared.clearAll()

        let signals: [Signal<Void, NoError>] = postboxes.map { postbox -> Signal<Void, NoError> in
            return solarDeleteRetainedMessages(postbox: postbox, refs: refs)
        }
        let isFinished: Signal<Bool, NoError> = combineLatest(signals)
        |> map { _ -> Bool in
            return true
        }
        let _ = (isFinished
        |> timeout(5.0, queue: Queue.concurrentDefaultQueue(), alternate: .single(false))
        |> take(1)
        |> deliverOnMainQueue).start(next: { isFinished in
            // What could not be deleted in time is deleted when the app is opened again.
            if isFinished {
                SolarMessageVault.shared.forgetErasedMessages()
            }
            UserDefaults.standard.synchronize()
            exit(0)
        })
    }
}
