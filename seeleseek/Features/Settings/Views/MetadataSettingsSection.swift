import SwiftUI
import SeeleseekCore

struct MetadataSettingsSection: View {
    @Bindable var settings: SettingsState

    var body: some View {
        VStack(alignment: .leading, spacing: SeeleSpacing.md) {
            settingsHeader("Metadata")

            settingsGroup("Downloads") {
                settingsToggle("Set album art as folder icon", isOn: $settings.setFolderIcons)
            }
        }
    }
}

#if DEBUG
#Preview {
    ScrollView {
        MetadataSettingsSection(settings: SettingsState())
            .padding()
    }
    .frame(width: 500, height: 300)
    .background(SeeleColors.background)
}
#endif
