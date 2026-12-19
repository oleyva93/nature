import SwiftUI

enum AppSection: Hashable { case home, reels, exam, games, profile }

struct MainView: View {
    @State private var selectedSection = AppSection.home
    @State private var reelsTopic: Topic?

    var body: some View {
        TabView(selection: $selectedSection) {
            Tab("Inicio", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill", value: AppSection.home) {
                HomeView { topic in
                    reelsTopic = topic
                    selectedSection = .reels
                }
            }
            Tab("Reels", systemImage: "rectangle.stack.fill", value: AppSection.reels) { ReelsView(topic: $reelsTopic) }
            Tab("Examen", systemImage: "checkmark.seal.fill", value: AppSection.exam) { ExamView() }
            Tab("Juegos", systemImage: "gamecontroller.fill", value: AppSection.games) { GamesView() }
            Tab("Perfil", systemImage: "person.crop.circle.fill", value: AppSection.profile) { ProfileView() }
        }
        .tabViewStyle(.sidebarAdaptable)
        // Reels has a colored background where the pink is unreadable.
        .tint(selectedSection == .reels ? .white : .mexicanPink)
    }
}
