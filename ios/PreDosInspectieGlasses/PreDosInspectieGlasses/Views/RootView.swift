import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationStack {
            if model.token == nil {
                PairingView()
            } else {
                HomeView()
            }
        }
    }
}

struct PairingView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("PreDos") {
                TextField("https://predos-app.vercel.app", text: $model.baseURLString)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                TextField("Koppelingscode", text: $model.pairingCode)
                    .keyboardType(.numberPad)
            }
            Section {
                Button("Koppel iOS Bril-app") {
                    Task { await model.pair() }
                }
            } footer: {
                Text("Genereer de code op /inspectie in PreDos. De code blijft tien minuten geldig.")
            }
            if !model.errorMessage.isEmpty {
                Section { Text(model.errorMessage).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Koppelen")
    }
}

struct HomeView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        List {
            Section("Account") {
                Text(model.userName.isEmpty ? "Gekoppeld" : model.userName)
                Text(model.organizationName).foregroundStyle(.secondary)
            }
            Section("Ray-Ban Meta") {
                Text(model.registrationLabel)
                Text(model.glassesStatus).font(.footnote).foregroundStyle(.secondary)
                Button("Registreer bij Meta AI") {
                    Task { await model.registerGlasses() }
                }
                Button("Start DeviceSession en live stream") {
                    Task { await model.prepareCamera() }
                }
                Button("Mock Device Kit inschakelen") {
                    model.enableMock()
                }
            }
            Section("Inspecties") {
                if model.sites.count > 1 {
                    Picker("Vestiging", selection: $model.selectedSiteId) {
                        ForEach(model.sites) { site in
                            Text(site.name).tag(Optional(site.id))
                        }
                    }
                }
                Button("Nieuwe standaardinspectie") {
                    Task { await model.startNewInspection() }
                }
                ForEach(model.inspections) { inspection in
                    Button {
                        model.selectedInspectionId = inspection.id
                    } label: {
                        VStack(alignment: .leading) {
                            Text(inspection.title)
                            Text("\(inspection.siteName) · \(inspection.status)").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if model.selectedInspectionId != nil {
                Section {
                    NavigationLink("Open hands-free inspectie") {
                        InspectionView()
                    }
                }
            }
            Section {
                NavigationLink("Instellingen") { SettingsView() }
                Button("Uitloggen en opnieuw koppelen", role: .destructive) {
                    model.signOut()
                }
            }
            if !model.errorMessage.isEmpty {
                Section { Text(model.errorMessage).foregroundStyle(.red) }
            }
            if !model.infoMessage.isEmpty {
                Section { Text(model.infoMessage) }
            }
        }
        .navigationTitle("Werkplekinspectie")
        .task {
            do {
                try await model.refreshInspections()
            } catch {
                model.handleAPIError(error)
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("PreDos") {
                TextField("Basis-URL", text: $model.baseURLString)
                    .textInputAutocapitalization(.never)
                Button("Bewaar URL") { model.persistSettings() }
            }
            Section("Brilcamera") {
                Picker("Resolutie", selection: $model.resolution) {
                    ForEach(StreamResolutionOption.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                Picker("Beeldsnelheid", selection: $model.frameRate) {
                    ForEach(StreamFrameRateOption.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                Picker("Apparaat", selection: $model.selectedDeviceId) {
                    Text("Automatisch kiezen").tag(String?.none)
                    ForEach(model.devices) { device in
                        Text(device.name).tag(Optional(device.id))
                    }
                }
            }
            Section("Mock") {
                Text(model.mockEnabled ? "Mock Device Kit of simulator is actief." : "Live Ray-Ban Meta")
                Button("Tik op de bril simuleren") { model.glasses.simulateTap(); model.syncGlasses() }
                Button("Bril afzetten simuleren") { model.glasses.simulateDoff(); model.syncGlasses() }
                Button("Pootjes sluiten simuleren") { model.glasses.simulateFold(); model.syncGlasses() }
                Button("Bril opnieuw opzetten") { model.glasses.simulateDon(); model.syncGlasses() }
            }
        }
        .navigationTitle("Instellingen")
    }
}

struct InspectionView: View {
    @EnvironmentObject private var model: AppModel
    @State private var draft = ""

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Color.black
                if let preview = model.preview {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFill()
                } else {
                    Text("Nog geen brilbeeld").foregroundStyle(.white)
                }
            }
            .frame(maxHeight: 320)
            .clipped()
            Text(model.streamLabel).font(.headline)
            Text(model.glassesStatus).font(.footnote).foregroundStyle(.secondary)
            if let current = model.items.first(where: { $0.id == model.currentItemId }) {
                Text(current.title).font(.title3.weight(.semibold))
                Text(current.prompt).font(.subheadline)
            }
            if !model.heard.isEmpty {
                Text("Jij: \(model.heard)").font(.subheadline)
            }
            if !model.caption.isEmpty {
                Text(model.caption)
            }
            Spacer()
            HStack {
                TextField("Typ een antwoord of commando", text: $draft)
                    .textFieldStyle(.roundedBorder)
                Button("Stuur") {
                    let text = draft
                    draft = ""
                    Task { await model.sendManual(text) }
                }
            }
            Button("Start hands-free inspectie") {
                Task { await model.startLoop() }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .navigationTitle("Hands-free")
        .task {
            await model.prepareCamera()
        }
    }
}
