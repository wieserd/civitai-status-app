import Foundation
import SwiftUI

public enum SystemHealth: String, Codable, CaseIterable {
    case operational = "Operational"
    case degraded = "Degraded Performance"
    case partialOutage = "Partial Outage"
    case majorOutage = "Major Outage"
    case unknown = "Checking..."

    public var iconName: String {
        switch self {
        case .operational:
            return "checkmark.circle.fill"
        case .degraded:
            return "exclamationmark.triangle.fill"
        case .partialOutage:
            return "exclamationmark.circle.fill"
        case .majorOutage:
            return "xmark.octagon.fill"
        case .unknown:
            return "waveform.path.ecg"
        }
    }

    public var statusColor: Color {
        switch self {
        case .operational:
            return Color.green
        case .degraded:
            return Color.yellow
        case .partialOutage:
            return Color.orange
        case .majorOutage:
            return Color.red
        case .unknown:
            return Color.gray
        }
    }
}

public struct ServiceComponent: Identifiable, Equatable {
    public let id: String
    public let name: String
    public var status: SystemHealth
    public var latencyMs: Double?
    public var detail: String?

    public init(id: String = UUID().uuidString, name: String, status: SystemHealth = .unknown, latencyMs: Double? = nil, detail: String? = nil) {
        self.id = id
        self.name = name
        self.status = status
        self.latencyMs = latencyMs
        self.detail = detail
    }
}

public enum EcosystemAvailability: String, Codable {
    case working = "Working"
    case unavailable = "Unavailable"
    case degraded = "Degraded"
    case unverified = "Unverified"

    public var badgeColor: Color {
        switch self {
        case .working: return .green
        case .unavailable: return .red
        case .degraded: return .orange
        case .unverified: return .gray
        }
    }
}

public struct BaseModelStatus: Identifiable, Equatable {
    public let id: String
    public let name: String
    public var availability: EcosystemAvailability
    public var notice: String?
    public var isUncertain: Bool
    public var uncertaintyReason: String?

    public init(
        id: String = UUID().uuidString,
        name: String,
        availability: EcosystemAvailability = .unverified,
        notice: String? = nil,
        isUncertain: Bool = false,
        uncertaintyReason: String? = nil
    ) {
        self.id = id
        self.name = name
        self.availability = availability
        self.notice = notice
        self.isUncertain = isUncertain
        self.uncertaintyReason = uncertaintyReason
    }
}

public struct StatusIncident: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let impact: SystemHealth
    public let message: String
    public let updatedAt: Date

    public init(id: String = UUID().uuidString, title: String, impact: SystemHealth, message: String, updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.impact = impact
        self.message = message
        self.updatedAt = updatedAt
    }
}
