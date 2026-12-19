import AuthenticationServices
import ClerkKit
import ClerkKitUI
import SwiftUI

struct LoginView: View {
    /// When set: Clerk isn't configured and the user enters without an account.
    var continueAsGuest: (() -> Void)?
    @State private var isShowingEmailSignIn = false
    @State private var signingInProvider: OAuthProvider?
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            Text("nature").font(.display(.title)).padding(.top, 20)
            Spacer(minLength: 12)
            Sunrise().frame(maxWidth: 340, maxHeight: 340)
            Spacer(minLength: 12)
            Text("México se\naprende jugando")
                .font(.display(.title2))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 24)
            VStack(spacing: 10) {
                if let continueAsGuest {
                    Button("Probar sin cuenta", action: continueAsGuest)
                        .buttonStyle(PillButtonStyle(color: .primary, textColor: .appBackground))
                } else {
                    signInButton("Continuar con Google", .google) { Image(.googleLogo).resizable() }
                    signInButton("Continuar con Apple", .apple) {
                        Image(systemName: "apple.logo").resizable().scaledToFit()
                    }
                    signInButton("Continuar con X", .x) { Image(.xLogo).resizable().padding(1) }
                    Button("Usar mi correo") { isShowingEmailSignIn = true }
                        .buttonStyle(PillButtonStyle(color: .surface, textColor: .primary))
                }
                if let error {
                    Text(error).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
                }
            }
            .disabled(signingInProvider != nil)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground.ignoresSafeArea())
        .sheet(isPresented: $isShowingEmailSignIn) { AuthView() }
    }

    private func signInButton(
        _ title: String, _ provider: OAuthProvider, @ViewBuilder logo: () -> some View
    ) -> some View {
        Button { signIn(with: provider) } label: {
            HStack(spacing: 10) {
                if signingInProvider == provider {
                    ProgressView().tint(Color.appBackground).frame(width: 20, height: 20)
                } else {
                    logo().frame(width: 20, height: 20).accessibilityHidden(true)
                }
                Text(title)
            }
        }
        .buttonStyle(PillButtonStyle(color: .primary, textColor: .appBackground))
    }

    private func signIn(with provider: OAuthProvider) {
        signingInProvider = provider
        error = nil
        Task {
            defer { signingInProvider = nil }
            do {
                // On the first sign-in, Clerk creates the account in the same step.
                try await Clerk.shared.auth.signInWithOAuth(provider: provider)
                if Clerk.shared.user == nil { error = "Falta un dato para terminar. Prueba con tu correo." }
            } catch let authError as ASWebAuthenticationSessionError where authError.code == .canceledLogin {
                return
            } catch is CancellationError {
                return
            } catch {
                self.error = "No se pudo entrar. Revisa tu conexión e inténtalo de nuevo."
            }
        }
    }
}

/// Sol rising behind a striped pyramid.
private struct Sunrise: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasRisen = false

    var body: some View {
        GeometryReader { geo in
            let l = min(geo.size.width, geo.size.height)
            ZStack(alignment: .bottom) {
                SunMascot(mood: .normal, halo: [.mexicanPink, Color(hex: 0xE0521C), .mexicanPink], isAnimated: true)
                    .frame(width: l * 0.86, height: l * 0.86)
                    .offset(y: hasRisen ? -l * 0.14 : l * 0.2)
                ZStack(alignment: .bottom) {
                    ForEach(0..<6, id: \.self) { i in
                        Pyramid(margin: CGFloat(i) * l * 0.027)
                            .fill(i.isMultiple(of: 2) ? Color(hex: 0x00A06A) : .appBackground)
                            .frame(width: l, height: l * 0.42)
                    }
                }
            }
            .frame(width: l, height: l, alignment: .bottom)
            .clipped()
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(duration: 1.2, bounce: 0.35).delay(0.15)) { hasRisen = true }
        }
    }
}

/// Stepped pyramid. The margin shrinks every edge equally so all stripes have the same width.
private struct Pyramid: Shape {
    let margin: CGFloat

    func path(in r: CGRect) -> Path {
        let stepCount = 4
        let stepHeight = r.height / CGFloat(stepCount)
        let stepInset = r.width * 0.3 / CGFloat(stepCount - 1)
        var leftPoints = [CGPoint(x: r.minX + margin, y: r.maxY)]
        for i in 0..<stepCount {
            let x = r.minX + margin + CGFloat(i) * stepInset
            let roofY = min(r.maxY, r.maxY - CGFloat(i + 1) * stepHeight + margin)
            leftPoints += [CGPoint(x: x, y: leftPoints[leftPoints.count - 1].y), CGPoint(x: x, y: roofY)]
        }
        let rightPoints = leftPoints.reversed().map { CGPoint(x: r.minX + r.maxX - $0.x, y: $0.y) }
        return Path { p in
            p.addLines(leftPoints + rightPoints)
            p.closeSubpath()
        }
    }
}
