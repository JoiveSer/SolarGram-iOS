import Foundation
import Postbox
internal import TelegramApi
import SwiftSignalKit

/// After a message goes out in ghost mode the account appears online for about 1.5 seconds, as if its owner had only looked in to answer.
final class SolarOnlineBlink: @unchecked Sendable {
    static let shared = SolarOnlineBlink()

    private static let duration: Double = 1.5

    private let lock = NSLock()
    private var disposables: [EnginePeer.Id: MetaDisposable] = [:]

    private init() {
    }

    private func disposable(accountPeerId: EnginePeer.Id) -> MetaDisposable {
        self.lock.lock()
        defer {
            self.lock.unlock()
        }
        if let current = self.disposables[accountPeerId] {
            return current
        }
        let disposable = MetaDisposable()
        self.disposables[accountPeerId] = disposable
        return disposable
    }

    func messageSent(network: Network, accountPeerId: EnginePeer.Id) {
        let solar = SolarSettingsStore.shared.snapshot
        // Without one of these the account simply stays online, and there is nothing to end.
        guard solar.onlineBlink, solar.ghostHideOnline || solar.sendOfflinePacketAfterOnline, !solar.eternalOnline else {
            return
        }

        let online: Signal<Void, NoError> = network.request(Api.functions.account.updateStatus(offline: .boolFalse))
        |> map { _ -> Void in
        }
        |> `catch` { _ -> Signal<Void, NoError> in
            return .complete()
        }
        let offline: Signal<Void, NoError> = network.request(Api.functions.account.updateStatus(offline: .boolTrue))
        |> map { _ -> Void in
        }
        |> `catch` { _ -> Signal<Void, NoError> in
            return .complete()
        }
        // The next message restarts the countdown.
        self.disposable(accountPeerId: accountPeerId).set((online
        |> then(offline |> delay(SolarOnlineBlink.duration, queue: Queue.concurrentDefaultQueue()))).start())
    }
}
