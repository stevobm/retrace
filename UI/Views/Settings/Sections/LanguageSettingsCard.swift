import SwiftUI
import Shared
import App

/// Language selection card in Settings > General. Persists the in-app override
/// through `LocalizationManager` and records the change as a daily metric.
struct LanguageSettingsCard: View {
    let coordinator: AppCoordinator

    @ObservedObject private var localization = LocalizationManager.shared

    var body: some View {
        ModernSettingsCard(title: "Language", icon: "globe") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("App Language")
                            .font(.retraceCalloutMedium)
                            .foregroundColor(.retracePrimary)

                        Text("Choose the interface language. System follows macOS.")
                            .font(.retraceCaption2)
                            .foregroundColor(.retraceSecondary)
                    }

                    Spacer()

                    Picker("", selection: languageBinding) {
                        ForEach(AppLanguage.allCases, id: \.rawValue) { language in
                            Text(language.displayName.l10nKey)
                                .tag(language)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 180)
                }

                Text("Most surfaces switch immediately. Menus and a few windows finish switching the next time Retrace starts.")
                    .font(.retraceCaption2)
                    .foregroundColor(.retraceSecondary)
            }
        }
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { localization.language },
            set: { newLanguage in
                let previous = localization.language
                localization.setLanguage(newLanguage)
                guard previous != newLanguage else { return }
                UIMetricsRecorder.recordDictionary(
                    coordinator: coordinator,
                    type: .languageChanged,
                    payload: ["to": newLanguage.rawValue]
                )
            }
        )
    }
}
