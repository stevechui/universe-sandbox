import Foundation

/// Codable snapshot of the whole universe, used for save/restore (and later, multiplayer sync).
public struct UniverseSnapshot: Codable, Sendable {
    public static let currentVersion = 1
    public var version: Int
    public var time: Double
    public var bodies: [Body]

    public init(time: Double, bodies: [Body]) {
        self.version = Self.currentVersion
        self.time = time
        self.bodies = bodies
    }

    public init(_ sim: Simulation) { self.init(time: sim.time, bodies: sim.bodies) }

    public func encoded() throws -> Data { try JSONEncoder().encode(self) }

    public static func decode(_ data: Data) throws -> UniverseSnapshot {
        try JSONDecoder().decode(UniverseSnapshot.self, from: data)
    }
}

/// Seam for the deferred multiplayer phase (Firebase / GameKit implementations plug in here).
public protocol SyncService: AnyObject {
    var roomCode: String { get }
    func publish(_ snapshot: UniverseSnapshot)
    var onRemoteSnapshot: ((UniverseSnapshot) -> Void)? { get set }
}
