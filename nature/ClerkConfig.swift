/// The Publishable Key (pk_test_… / pk_live_…) is public. Never put the Secret Key (sk_…) here.
nonisolated enum ClerkConfig {
    static let publishableKey = "pk_test_dHJ1c3RpbmctY3JhbmUtMzkzNi5jbGVyay5hY2NvdW50cy5kZXYk"
    static var isConfigured: Bool { !publishableKey.isEmpty }
}
