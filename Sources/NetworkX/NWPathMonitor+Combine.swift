//
//  NWPathMonitor+Combine.swift
//  NetworkConnectivity
//
//  Created by Zafar on 13/07/21.
//
import Combine
import Network

// MARK: - NWPathMonitor Subscription

private protocol NetworkStatusReceiver: AnyObject, Sendable {
    func receive(_ status: NWPath.Status)
}

public extension NWPathMonitor {
    /// `@unchecked Sendable`: it holds only `let`s, and the subscriber receives values
    /// only from `monitor`'s handler, which runs on `queue`.
    final class NetworkStatusSubscription<S: Subscriber>: Subscription, NetworkStatusReceiver,
        @unchecked Sendable where S.Input == NWPath.Status {
        private let subscriber: S?

        private let monitor: NWPathMonitor
        private let queue: DispatchQueue

        init(
            subscriber: S,
            monitor: NWPathMonitor,
            queue: DispatchQueue
        ) {
            self.subscriber = subscriber
            self.monitor = monitor
            self.queue = queue
        }

        public func request(_: Subscribers.Demand) {
            // A non-generic reference, so the handler doesn't capture `S`'s metatype.
            monitor.pathUpdateHandler = { [weak receiver = self as any NetworkStatusReceiver] path in
                receiver?.receive(path.status)
            }

            monitor.start(queue: queue)
        }

        func receive(_ status: NWPath.Status) {
            _ = subscriber?.receive(status)
        }

        public func cancel() {
            // 3
            monitor.cancel()
        }
    }
}

// MARK: - NWPathMonitor Publisher

public extension NWPathMonitor {
    struct NetworkStatusPublisher: Publisher {
        // 1
        public typealias Output = NWPath.Status
        public typealias Failure = Never

        // 2
        private let monitor: NWPathMonitor
        private let queue: DispatchQueue

        init(monitor: NWPathMonitor,
             queue: DispatchQueue) {
            self.monitor = monitor
            self.queue = queue
        }

        public func receive<S: Subscriber>(subscriber: S) where Never == S.Failure, NWPath.Status == S.Input {
            let subscription = NetworkStatusSubscription(
                subscriber: subscriber,
                monitor: monitor,
                queue: queue
            )

            subscriber.receive(subscription: subscription)
        }
    }

    func publisher(queue: DispatchQueue) -> NWPathMonitor.NetworkStatusPublisher {
        return NetworkStatusPublisher(
            monitor: self, queue: queue
        )
    }
}
