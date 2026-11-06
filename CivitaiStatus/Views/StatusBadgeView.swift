import SwiftUI

public struct StatusBadgeView: View {
    public let status: SystemHealth

    public init(status: SystemHealth) {
        self.status = status
    }

    public var body: some View {
        HStack(spacing: 6) {
            Image(systemName: status.iconName)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(status.statusColor)

            Text(status.rawValue)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(status.statusColor.opacity(0.15))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(status.statusColor.opacity(0.35), lineWidth: 1)
        )
    }
}
