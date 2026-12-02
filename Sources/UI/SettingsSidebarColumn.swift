import SwiftUI

struct SettingsSidebarColumn: View {
    @Binding var selection: SettingsDestination?
    @Binding var searchText: String
    let providers: [ProviderConfigEntity]
    let servers: [MCPServerConfigEntity]
    let plugins: [SettingsView.PluginDescriptor]
    let onAddProvider: () -> Void
    let onAddServer: () -> Void
    let onDeleteProvider: (ProviderConfigEntity) -> Void
    let onDeleteServer: (MCPServerConfigEntity) -> Void
    let pluginEnabled: (String) -> Binding<Bool>

    @AppStorage(AppPreferenceKeys.settingsSidebarProvidersExpanded)
    private var providersExpanded = true
    @AppStorage(AppPreferenceKeys.settingsSidebarMCPServersExpanded)
    private var serversExpanded = true
    @AppStorage(AppPreferenceKeys.settingsSidebarPluginsExpanded)
    private var pluginsExpanded = true

    private var isSearching: Bool { !SettingsSearchSupport.trimmedSearchText(searchText).isEmpty }
    private var categories: [GeneralSettingsCategory] {
        SettingsSearchSupport.filteredGeneralCategories(searchText: searchText)
    }

    var body: some View {
        List(selection: $selection) {
            if !categories.isEmpty {
                Section("General") {
                    ForEach(categories) { category in
                        Label(category.label, systemImage: category.systemImage)
                            .tag(SettingsDestination.general(category))
                    }
                }
            }

            if !isSearching || !providers.isEmpty {
                Section(isExpanded: expansion($providersExpanded)) {
                    ForEach(providers) { provider in
                        HStack(spacing: 8) {
                            ProviderIconView(
                                iconID: provider.resolvedProviderIconID, fallbackSystemName: "network", size: 16
                            )
                            .frame(width: 20)
                            Text(provider.name).lineLimit(1)
                                .foregroundStyle(provider.isEnabled ? .primary : .secondary)
                        }
                        .help(provider.name)
                        .tag(SettingsDestination.provider(provider.id))
                        .contextMenu {
                            Button("Delete Provider…", role: .destructive) { onDeleteProvider(provider) }
                        }
                    }
                    SettingsSidebarAddRow(title: "Add Provider…", action: onAddProvider)
                } header: {
                    Text("Providers")
                }
            }

            if !isSearching || !servers.isEmpty {
                Section(isExpanded: expansion($serversExpanded)) {
                    ForEach(servers) { server in
                        HStack(spacing: 8) {
                            MCPIconView(iconID: server.resolvedMCPIconID, fallbackSystemName: "server.rack", size: 16)
                                .frame(width: 20)
                            Text(server.name).lineLimit(1)
                                .foregroundStyle(server.isEnabled ? .primary : .secondary)
                        }
                        .help(server.name)
                        .tag(SettingsDestination.server(server.id))
                        .contextMenu {
                            Button("Delete MCP Server…", role: .destructive) { onDeleteServer(server) }
                        }
                    }
                    SettingsSidebarAddRow(title: "Add MCP Server…", action: onAddServer)
                } header: {
                    Text("MCP Servers")
                }
            }

            if !plugins.isEmpty {
                Section(isExpanded: expansion($pluginsExpanded)) {
                    ForEach(plugins) { plugin in
                        Label(plugin.name, systemImage: plugin.systemImage)
                            .lineLimit(1)
                            .help(plugin.name)
                            .tag(SettingsDestination.plugin(plugin.id))
                            .contextMenu {
                                Toggle("Enabled", isOn: pluginEnabled(plugin.id))
                            }
                    }
                } header: {
                    Text("Plugins")
                }
            }
        }
        .listStyle(.sidebar)
        .labelStyle(SettingsNavigationLabelStyle())
        .listItemTint(.monochrome)
        .symbolRenderingMode(.monochrome)
        .symbolEffectsRemoved()
        .transaction(SettingsSidebarSymbolSupport.suppressAnimations)
        .onDeleteCommand {
            switch selection {
            case .provider(let id):
                if let provider = providers.first(where: { $0.id == id }) { onDeleteProvider(provider) }
            case .server(let id):
                if let server = servers.first(where: { $0.id == id }) { onDeleteServer(server) }
            case .general, .plugin, .none:
                break
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Menu {
                    Button("Add Provider…", action: onAddProvider)
                    Button("Add MCP Server…", action: onAddServer)
                } label: {
                    Image(systemName: "plus")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Add a connection")
                .accessibilityLabel("Add a connection")
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .overlay {
            if isSearching && categories.isEmpty && providers.isEmpty && servers.isEmpty && plugins.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .searchable(text: $searchText, placement: .sidebar, prompt: "Search settings")
        .toolbar(removing: .sidebarToggle)
        .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 300)
        .onAppear { revealSelection() }
        .onChange(of: selection) { _, _ in revealSelection() }
    }

    private func expansion(_ expanded: Binding<Bool>) -> Binding<Bool> {
        isSearching ? .constant(true) : expanded
    }

    private func revealSelection() {
        switch selection {
        case .provider: providersExpanded = true
        case .server: serversExpanded = true
        case .plugin: pluginsExpanded = true
        case .general, .none: break
        }
    }
}

private struct SettingsSidebarAddRow: View {
    let title: String
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 13.5, weight: .regular))
                    .frame(width: 20)
                    .contentTransition(.identity)
                Text(title)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(SettingsSidebarAddRowButtonStyle(isHovering: isHovering))
        .padding(.horizontal, -6)
        .padding(.vertical, -3)
        .onHover { isHovering = $0 }
    }
}

private struct SettingsSidebarAddRowButtonStyle: ButtonStyle {
    let isHovering: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isHovering || configuration.isPressed ? .primary : .secondary)
            .padding(.vertical, 3)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: JinRadius.small, style: .continuous)
                    .fill(backgroundColor(isPressed: configuration.isPressed))
            )
            .contentShape(RoundedRectangle(cornerRadius: JinRadius.small, style: .continuous))
    }

    private func backgroundColor(isPressed: Bool) -> Color {
        if isPressed {
            return Color.primary.opacity(0.11)
        }
        if isHovering {
            return Color.primary.opacity(0.06)
        }
        return Color.clear
    }
}

private struct SettingsNavigationLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon
                .font(.system(size: 13, weight: .regular))
                .frame(width: 20)
                .contentTransition(.identity)
            configuration.title
                .lineLimit(1)
        }
    }
}
