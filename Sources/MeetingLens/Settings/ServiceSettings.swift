import SwiftUI

/// Address, key and model of the person's own AI service.
struct ServiceSettings: View {
    @Bindable var setup: ServiceSetup
    @Bindable var settings: AppSettings

    var body: some View {
        Picker("Service", selection: $setup.preset) {
            ForEach(ServicePreset.allCases) { Text($0.name).tag($0) }
        }
        if setup.preset == .custom {
            TextField("Address", text: $setup.address, prompt: Text("https://example.com/v1")).autocorrectionDisabled()
        }
        SecureField("Key", text: $setup.key, prompt: Text(setup.preset.needsKey ? "Needed" : "If it needs one"))
            .onSubmit { Task { await setup.connect() } }
        HStack {
            state
            Spacer()
            if isConnected { Button("Disconnect", action: setup.disconnect) }
            Button(isConnected ? "Connect again" : "Connect") { Task { await setup.connect() } }
                .disabled(setup.connection == .connecting || setup.address.isBlank)
        }
        .alert("Send the text of your meetings to \(setup.host ?? "this service")?", isPresented: $setup.isAsking) {
            Button("Allow") { Task { await setup.allow() } }
            Button("Don't Allow", role: .cancel) {}
        } message: {
            Text("""
                MeetingLens sends it when you ask for notes or ask a question, and after every meeting if you turn that on: the transcript, \
                your own notes and your question. It never sends the sound. What this AI service does with the text is up to the service. \
                You can disconnect it here at any time.
                """)
        }
        if let models {
            Picker("Model", selection: $settings.serviceModel) {
                ForEach(models, id: \.self) { Text($0).tag($0) }
            }
        }
        if let host = setup.host {
            Label {
                Text("When you ask for notes or ask a question, the text of that meeting is sent to \(host). The sound never is. The key is kept in your keychain.")
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "arrow.up.forward.circle")
            }
            .font(.callout)
            .foregroundStyle(Color.softText)
        }
    }

    private var isConnected: Bool { if case .models = setup.connection { true } else { !settings.serviceModel.isEmpty } }

    /// The saved model alone, until the service has been asked for its list.
    private var models: [String]? {
        if case .models(let list) = setup.connection { return list }
        return settings.serviceModel.isEmpty ? nil : [settings.serviceModel]
    }

    @ViewBuilder private var state: some View {
        switch setup.connection {
        case .none where settings.serviceModel.isEmpty: Text("Not connected yet").foregroundStyle(Color.softText)
        case .none: Text("Ready").foregroundStyle(Color.softText)
        case .connecting:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Connecting to \(setup.host ?? "the service")").foregroundStyle(Color.softText)
            }
        case .models(let list): Label("Connected. \(list.count) \(list.count == 1 ? "model" : "models")", systemImage: "checkmark.circle.fill").foregroundStyle(Color.you)
        case .failed(let reason): ProblemText(reason).fixedSize(horizontal: false, vertical: true)
        }
    }
}
