import SwiftUI
import UIKit

struct RemoteHubView: View {
    @ObservedObject var store: AppSessionStore

    /// 当前子功能：0 = 远程灯语（粉紫），1 = 远程查看（橙）
    private var activeFeature: AuroraFeature {
        store.remoteHubTab == 1 ? .remote : .lights
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    segmentButton(title: "远程灯语", icon: "sparkles", tag: 0, feature: .lights)
                    segmentButton(title: "远程查看", icon: "video.fill", tag: 1, feature: .remote)
                }
                .padding(4)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .padding(.horizontal, AuroraMetrics.pagePadding)
                .padding(.top, 6)
                .padding(.bottom, 10)
                .background(AuroraBackdrop())

                if store.remoteHubTab == 1 {
                    RemoteViewScreen(store: store, remote: store.remoteView)
                } else {
                    LightShowView(store: store, control: store.vehicleControl)
                }
            }
            .background(AuroraBackdrop())
            .navigationTitle("灯语与远程")
            .onAppear {
                if store.remoteHubTab != 0 && store.remoteHubTab != 1 {
                    store.remoteHubTab = 0
                }
            }
        }
        .auroraAccent(activeFeature.color)
    }

    private func segmentButton(title: String, icon: String, tag: Int, feature: AuroraFeature) -> some View {
        let selected = (store.remoteHubTab == tag) || (tag == 0 && store.remoteHubTab != 1)
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                store.remoteHubTab = tag
            }
        } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? Color.white : Color.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    Group {
                        if selected {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [feature.badge.first ?? feature.color, feature.badge.last ?? feature.color],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        } else {
                            Color.clear
                        }
                    }
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.98))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
