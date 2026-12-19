import ClerkKit
import ClerkKitUI
import SwiftUI
#if os(iOS)
import UIKit
#endif

struct ProfileView: View {
    @Environment(ProgressStore.self) private var store
    @AppStorage(NotificationSettings.notificationsEnabled) private var notificationsEnabled = false
    @AppStorage(NotificationSettings.intervalMinutes) private var intervalMinutes = 30
    @AppStorage(NotificationSettings.startHour) private var startHour = 9
    @AppStorage(NotificationSettings.endHour) private var endHour = 21
    #if os(macOS)
    @AppStorage(NotificationSettings.displaySeconds) private var displaySeconds = 30
    @State private var usesPersistentStyle = true
    #endif
    @State private var isPermissionDenied = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openLink
    @State private var testResult: String?
    @State private var isConfirmingReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section { summary }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.mexicanPink)
                Section("Cuenta") {
                    if ClerkConfig.isConfigured {
                        ClerkAccountSection()
                    } else {
                        Text("Modo sin cuenta: falta la Publishable Key de Clerk.").foregroundStyle(.secondary)
                    }
                    LabeledContent("Progreso", value: syncDescription)
                }
                .listRowBackground(Color.surface)
                Section {
                    if isPermissionDenied {
                        Label("Los avisos de Nature están bloqueados en el sistema.", systemImage: "bell.slash.fill")
                            .foregroundStyle(.red)
                        Button("Abrir Ajustes") { if let url = Self.settingsURL { openLink(url) } }
                    }
                    Toggle("Recibir preguntas", isOn: $notificationsEnabled)
                    if notificationsEnabled {
                        Picker("Cada", selection: $intervalMinutes) {
                            ForEach(NotificationSettings.intervalOptions, id: \.self) { m in
                                Text(m < 60 ? "\(m) min" : "\(m / 60) h").tag(m)
                            }
                        }
                        Picker("Desde", selection: $startHour) {
                            ForEach(0..<endHour, id: \.self) { Text("\($0):00").tag($0) }
                        }
                        Picker("Hasta", selection: $endHour) {
                            ForEach((startHour + 1)...24, id: \.self) { Text("\($0):00").tag($0) }
                        }
                        #if os(macOS)
                        Picker("Duración en pantalla", selection: $displaySeconds) {
                            ForEach(NotificationSettings.displaySecondsOptions, id: \.self) { s in
                                Text(s == 0 ? "Hasta que la cierre" : "\(s) segundos").tag(s)
                            }
                        }
                        .onChange(of: displaySeconds) { NotificationScheduler.shared.monitorExpiration() }
                        if !usesPersistentStyle {
                            Label(
                                "Para que dure ese tiempo, pon las notificaciones de Nature en Persistente.",
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .font(.footnote)
                            Button("Abrir Ajustes") { if let url = Self.settingsURL { openLink(url) } }
                        }
                        #endif
                        Button("Enviar una de prueba") {
                            Task {
                                testResult = await NotificationScheduler.shared.sendTest()
                                    ? "Llega en 5 segundos. Si no la ves, desactiva el modo Concentración o No molestar."
                                    : "El sistema rechazó el aviso. Revisa los permisos de Nature en Ajustes."
                            }
                        }
                        if let testResult { Text(testResult).font(.footnote).foregroundStyle(.secondary) }
                    }
                } header: {
                    Text("Avisos con pregunta y respuesta")
                } footer: {
                    Text("Se programan 60 avisos a la vez y se renuevan cada vez que abres la app.")
                }
                .listRowBackground(Color.surface)
                Section {
                    Button("Reiniciar mi progreso", role: .destructive) { isConfirmingReset = true }
                } footer: {
                    Text("Borra tus rutas, XP, racha, exámenes y errores por repasar. Tu cuenta y tus avisos se conservan.")
                }
                .listRowBackground(Color.surface)
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Perfil")
            .alert("¿Reiniciar todo tu progreso?", isPresented: $isConfirmingReset) {
                Button("Cancelar", role: .cancel) {}
                Button("Borrar todo", role: .destructive) { Task { await store.reset() } }
            } message: {
                Text("Empezarás desde cero en todos tus dispositivos. No se puede deshacer.")
            }
            .task(id: scenePhase) {
                isPermissionDenied = await NotificationScheduler.shared.isDenied()
                #if os(macOS)
                usesPersistentStyle = await NotificationScheduler.shared.isPersistentStyle()
                #endif
            }
            .onChange(of: notificationsEnabled) { _, newValue in
                Task {
                    if newValue, await !NotificationScheduler.shared.requestPermission() {
                        isPermissionDenied = true
                        notificationsEnabled = false
                        return
                    }
                    if newValue { isPermissionDenied = false }
                    await NotificationScheduler.shared.reschedule(fromScratch: true)
                }
            }
            .onChange(of: [intervalMinutes, startHour, endHour]) { Task { await NotificationScheduler.shared.reschedule(fromScratch: true) } }
        }
    }

    private var summary: some View {
        let progress = store.progress
        let streak = progress.currentStreak()
        return VStack(alignment: .leading, spacing: 20) {
            SunMascot(mood: streak > 0 ? .happy : .normal, isAnimated: true).frame(width: 76, height: 76)
            HStack(alignment: .top, spacing: 0) {
                stat("\(streak)", streak == 1 ? "día de racha" : "días de racha")
                stat("\(progress.xp)", "XP")
                stat("\(progress.completedSteps.count)", progress.completedSteps.count == 1 ? "estación" : "estaciones")
            }
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            Waves(color: .black.opacity(0.12)).frame(width: 240, height: 240).offset(x: 70, y: -80)
        }
        .clipped()
    }

    private func stat(_ value: String, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.display(.title2)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(name).font(.footnote)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private static var settingsURL: URL? {
        #if os(iOS)
        URL(string: UIApplication.openNotificationSettingsURLString)
        #else
        URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        #endif
    }

    private var syncDescription: String {
        switch store.syncState {
        case .local: "Guardado en este dispositivo"
        case .syncing: "Sincronizando…"
        case .synced: "Guardado en tu cuenta"
        case .error: "Sin conexión: se enviará después"
        }
    }
}

private struct ClerkAccountSection: View {
    @Environment(Clerk.self) private var clerk

    var body: some View {
        HStack {
            Text(clerk.user?.primaryEmailAddress?.emailAddress ?? "Tu cuenta")
            Spacer()
            UserButton().frame(width: 36, height: 36)
        }
        Button("Cerrar sesión", role: .destructive) {
            Task {
                await ProgressStore.shared.sync()
                try? await clerk.auth.signOut()
            }
        }
    }
}
