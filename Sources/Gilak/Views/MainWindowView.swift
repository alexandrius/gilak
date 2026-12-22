import GilakCore
import SwiftUI

struct MainWindowView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        HStack(spacing: 0) {
            SidebarView()
                .frame(width: 230)

            Rectangle()
                .fill(Color.primary.opacity(0.07))
                .frame(width: 1)
                .ignoresSafeArea()

            ZStack {
                AppBackground()
                content
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 1060, minHeight: 700)
        .background(Color(nsColor: .windowBackgroundColor))
        .background {
            SettingsDockVisibility(windowChanged: coordinator.setMainWindow)
                .frame(width: 0, height: 0)
        }
        .task {
            coordinator.start()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch coordinator.selectedSection {
        case .dashboard:
            DashboardView()
        case .rules:
            RulesView()
        case .settings:
            SettingsView()
        }
    }
}
