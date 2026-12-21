import SwiftUI
import LeeoKit

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @State private var showGuide = false
    /// 팁 상품은 앱이 뜬 뒤에 온다. 올 때까지는 요금제와 응원 칸을 통째로 세우지 않는다(빈 머리만 남지 않게).
    @ObservedObject private var tipJar = ShutterLinkSpec.tipJar
    /// 응원한 사람(브론즈부터)에게는 내 회원 카드 줄이 선다.
    @ObservedObject private var membership = LeeoMembership.shared

    var body: some View {
        NavigationStack {
            Form {
                // 요금제와 응원 - 설정 맨 위. 무료 앱이라 개발자 응원하기 → 내 회원 카드.
                if tipJar.isAvailable || membership.grade != nil {
                    Section {
                        LeeoTipJarLink<ShutterLinkSpec>(tipJar: tipJar)
                        LeeoMemberCardRow<ShutterLinkSpec>()
                    } header: {
                        Text(LeeoTipText.planSection)
                    }
                }

                Section {
                    Toggle(isOn: $settings.voiceCountdown) {
                        Label("Voice countdown", systemImage: "speaker.wave.2.fill")
                    }
                    Toggle(isOn: $settings.flashCountdown) {
                        Label("Flash light countdown", systemImage: "flashlight.on.fill")
                    }
                }

                Section("Viewfinder") {
                    Toggle(isOn: $settings.showLevel) {
                        Label("Level", systemImage: "level.fill")
                    }
                    Toggle(isOn: $settings.showFaceCount) {
                        Label("People counter", systemImage: "person.2.fill")
                    }
                }

                Section {
                    Toggle(isOn: $settings.saveToPhotos) {
                        Label("Save to Photos", systemImage: "photo.on.rectangle")
                    }
                    Toggle(isOn: $settings.sendPhotosToRemote) {
                        Label("Send photos to the remote", systemImage: "iphone.and.arrow.forward")
                    }
                } header: {
                    Text("Photos")
                } footer: {
                    Text("Every shot is also kept in the ShutterLink gallery. When sending is on, the person holding the remote gets a copy of each photo they take.")
                        .font(.body)
                }

                Section("Help") {
                    Button {
                        showGuide = true
                    } label: {
                        Label("How to use ShutterLink", systemImage: "questionmark.circle")
                    }
                    LeeoShareAppLink<ShutterLinkSpec>()
                    // Siri와 단축어 — 앱을 열지 않고 Siri 에게 할 수 있는 말 (LeeoKit).
                    NavigationLink(LeeoShortcutsText.entry) { LeeoShortcutsView(appName: ShutterLinkSpec.displayName) }
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<ShutterLinkSpec>() }
                    // 함께 쓰는 앱 - 같은 사람이 만든 다른 앱 (LeeoKit)
                    LeeoFamilySettingsRow<ShutterLinkSpec>()
                    NavigationLink { LeeoVaultView(appName: ShutterLinkSpec.displayName) } label: {
                        Label(LeeoVaultText.entry, systemImage: "externaldrive.badge.timemachine")
                    }
                    LeeoDataPromiseLink<ShutterLinkSpec>()
                    LabeledContent("Version", value: Bundle.main.appVersion)
                }
            }
            .font(.body)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .fullScreenCover(isPresented: $showGuide) {
                OnboardingView { showGuide = false }
                    .foldConfined()
            }
        }
    }
}

extension Bundle {
    var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
