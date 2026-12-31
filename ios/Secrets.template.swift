// Copy to Erlo/Secrets.swift (gitignored) — or just run
// ios/scripts/make_secrets.sh, which fills it in from $OPENAI_API_KEY or the
// macOS Erlo config. Lives outside Erlo/ so XcodeGen does not compile it
// alongside the generated file and collide on the `Secrets` symbol.
//
// Baked in at build time rather than configured at runtime: the app and the
// keyboard are separate sandboxes, so runtime config would need a sync
// mechanism. The key is extractable from the binary — fine for personal
// sideloading, never hand this build to anyone.
enum Secrets {
    static let openAIAPIKey = "<sk-...>"
    static let transcriptionModel = "gpt-4o-mini-transcribe"
    static let transcriptionEndpoint = "https://api.openai.com/v1/audio/transcriptions"
}
