import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var manager: OBDManager
    @State private var confirmReset = false

    var body: some View {
        Form {
            Section {
                Picker("Moteur", selection: $settings.engineID) {
                    ForEach(EngineProfile.clio2) { engine in
                        Text("\(engine.name) – \(engine.code)").tag(engine.id)
                    }
                }
                .onChange(of: settings.engineID) { _ in
                    settings.volumetricEfficiency = settings.engine.defaultVE
                }
                if settings.isCustomEngine {
                    Stepper(value: $settings.customDisplacement, in: 0.8...3.5, step: 0.05) {
                        InfoRow(label: "Cylindrée", value: SignalDef.number(settings.customDisplacement, decimals: 2) + " L")
                    }
                    Toggle("Moteur diesel", isOn: $settings.customDiesel)
                }
                VStack(alignment: .leading) {
                    InfoRow(label: "Correction consommation", value: "\(Int((settings.volumetricEfficiency * 100).rounded())) %")
                    Slider(value: $settings.volumetricEfficiency, in: 0.5...1.2, step: 0.01)
                }
                Text(settings.engine.note)
                    .font(.caption)
                    .foregroundColor(.secondary)
            } header: {
                Text("Véhicule : Renault Clio 2")
            } footer: {
                Text("La consommation est estimée à partir du régime, de la pression d'admission et de la température d'air (moteurs essence). Pour la calibrer : faites un plein, comparez avec la consommation affichée sur quelques trajets et ajustez ce pourcentage (valeur plus haute = consommation plus élevée).")
            }

            Section {
                Toggle("Connexion automatique", isOn: $settings.autoConnect)
                Picker("Protocole", selection: $settings.protocolCommand) {
                    ForEach(ProtocolChoice.all) { choice in
                        Text(choice.label).tag(choice.id)
                    }
                }
                Toggle("En-têtes (identifier les calculateurs)", isOn: $settings.headersOn)
                Toggle("Optimisation « 1 réponse » (plus rapide)", isOn: $settings.singleResponse)
                Picker("Temporisation adaptative", selection: $settings.adaptiveTiming) {
                    Text("Désactivée (AT0)").tag(0)
                    Text("Normale (AT1)").tag(1)
                    Text("Agressive (AT2)").tag(2)
                }
            } header: {
                Text("Communication OBD")
            } footer: {
                Text("Clio 2 : ligne K (ISO 14230-4 KWP2000 ou ISO 9141-2). Si la connexion échoue, forcez « KWP init rapide », puis « KWP init 5 bauds », puis « ISO 9141-2 ». Les changements s'appliquent à la prochaine connexion.")
            }

            Section {
                Picker("Fréquence d'écriture", selection: $settings.logRateHz) {
                    Text("1 ligne / s").tag(1.0)
                    Text("2 lignes / s").tag(2.0)
                    Text("5 lignes / s").tag(5.0)
                    Text("10 lignes / s").tag(10.0)
                }
                Toggle("Enregistrer la position GPS", isOn: $settings.gpsLogging)
                Toggle("Continuer écran verrouillé", isOn: $settings.backgroundRecording)
                Picker("Format CSV", selection: $settings.csvExcelFR) {
                    Text("Excel français ( ; et , )").tag(true)
                    Text("International ( , et . )").tag(false)
                }
                Toggle("Garder l'écran allumé", isOn: $settings.keepScreenOn)
                    .onChange(of: settings.keepScreenOn) { _ in manager.applyIdleTimer() }
            } header: {
                Text("Enregistrement des trajets")
            } footer: {
                Text("Toutes les valeurs supportées par le calculateur sont enregistrées (sauf celles réglées sur « Ne pas lire »). « Continuer écran verrouillé » utilise la localisation en arrière-plan : autorisez la position « Lorsque l'app est active ». Sur la ligne K, chaque valeur est rafraîchie en moyenne 1 à 2 fois par seconde : une fréquence d'écriture plus élevée répète les dernières valeurs.")
            }

            Section {
                if !manager.location.isAuthorized {
                    Button("Autoriser la localisation") { manager.location.requestPermission() }
                }
                Button("Rétablir les fréquences de lecture par défaut") {
                    settings.periodOverrides = [:]
                }
                Button("Réinitialiser le tableau de bord", role: .destructive) {
                    confirmReset = true
                }
            }
        }
        .darkListBackground()
        .navigationTitle("Réglages")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Réinitialiser le tableau de bord ?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Réinitialiser", role: .destructive) { settings.resetEngineDefaults() }
            Button("Annuler", role: .cancel) {}
        }
    }
}

struct HelpView: View {
    var body: some View {
        List {
            Section("Quel adaptateur ?") {
                helpText("Un iPhone ne peut PAS utiliser les adaptateurs ELM327 « Bluetooth classique » (Bluetooth 2.0, appairage avec code 1234). Il faut un adaptateur **WiFi** ou **Bluetooth 4.0 / BLE** (par exemple Vgate iCar Pro BLE, OBDLink CX, Veepeak BLE+…).")
                helpText("Évitez les clones « v2.1 » bas de gamme : beaucoup gèrent mal la ligne K utilisée par la Clio 2. Un adaptateur à puce ELM327 v1.5 authentique ou STN (OBDLink) est le plus fiable.")
            }
            Section("Brancher sur la Clio 2") {
                helpText("La prise OBD (16 broches) se trouve généralement côté conducteur, derrière le cache de la boîte à fusibles sous le volant (selon les phases, elle peut aussi être dans le vide-poche de la console).")
                helpText("Branchez l'adaptateur, mettez le contact (ou démarrez le moteur), puis connectez-vous dans l'app. La première connexion sur la ligne K peut prendre 5 à 15 secondes.")
                helpText("Les Clio 2 essence sont conformes EOBD à partir de 2000-2001 environ, les diesel à partir de 2003-2004. Sur les modèles plus anciens, le calculateur peut ne pas répondre aux requêtes OBD standard.")
            }
            Section("Ce que l'application lit") {
                helpText("**Toutes les valeurs OBD standard** que le calculateur moteur fournit (mode 01) : régime, vitesse, charge, températures, pression d'admission, avance, papillon, sondes lambda, corrections de richesse… La liste exacte dépend du calculateur (onglet Données).")
                helpText("**Codes défauts** mémorisés et en attente (modes 03/07) avec description en français, arrêt sur image (mode 02), tests de préparation, effacement (mode 04), tests embarqués (mode 06) et identification (mode 09).")
                helpText("Les calculateurs non moteur (ABS, airbag, habitacle UCH…) utilisent des protocoles propres à Renault, non accessibles en OBD standard. Le terminal permet toutefois d'envoyer vos propres commandes.")
            }
            Section("Enregistrer un trajet") {
                helpText("Touchez **Enregistrer** sur le tableau de bord. Chaque trajet crée un fichier CSV (une colonne par valeur + GPS) visible dans l'onglet Trajets et dans l'app **Fichiers > Sur mon iPhone > OBD Clio > Trajets**.")
                helpText("Pour enregistrer écran verrouillé, laissez « Continuer écran verrouillé » activé et autorisez la localisation.")
            }
            Section("Application installée avec Sideloadly") {
                helpText("Avec un identifiant Apple gratuit, l'application doit être réinstallée tous les 7 jours (vos trajets enregistrés sont conservés si vous réinstallez par-dessus sans supprimer l'app).")
            }
        }
        .darkListBackground()
        .navigationTitle("Aide")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func helpText(_ markdown: String) -> some View {
        Text(.init(markdown))
            .font(.callout)
            .padding(.vertical, 2)
    }
}
