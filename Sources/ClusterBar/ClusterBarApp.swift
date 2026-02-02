import AppKit
import ClusterBarCore
import SwiftUI

@main
struct ClusterBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
        }
    }
}

struct SettingsView: View {
    @State private var settings = SettingsStore.shared
    
    var body: some View {
        TabView {
            GeneralSettingsView(settings: settings)
                .tabItem {
                    Label("General", systemImage: "gear")
                }
            
            AboutView()
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 350, height: 200)
    }
}

struct GeneralSettingsView: View {
    @Bindable var settings: SettingsStore
    
    var body: some View {
        Form {
            Section {
                Picker("Auto-refresh", selection: $settings.refreshInterval) {
                    ForEach(RefreshInterval.allCases) { interval in
                        Text(interval.displayName).tag(interval)
                    }
                }
                .pickerStyle(.menu)
            } header: {
                Text("Refresh")
            } footer: {
                Text("Resources are fetched in background for all clusters.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct AboutView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "cube.transparent")
                .font(.system(size: 40))
                .foregroundColor(.accentColor)
            
            VStack(spacing: 4) {
                Text("ClusterBar")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Version 1.1.0")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Text("Kubernetes Context Switcher\nwith Resource Overview")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Spacer()
        }
        .padding(24)
    }
}
