import SwiftUI

public struct ComponentRowView: View {
    public let component: ServiceComponent

    public init(component: ServiceComponent) {
        self.component = component
    }

    public var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(component.status.statusColor)
                .frame(width: 8, height: 8)
                .shadow(color: component.status.statusColor.opacity(0.5), radius: 2)

            Text(component.name)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.primary)

            Spacer()

            if let detail = component.detail {
                Text(detail)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(component.status == .operational ? .secondary : component.status.statusColor)
            }
        }
        .padding(.vertical, 3)
    }
}
