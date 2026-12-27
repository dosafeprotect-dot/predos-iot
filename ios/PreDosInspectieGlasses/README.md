# PreDos Inspectie Bril (iOS)

Native iOS-companion voor de werkplekinspectie in PreDos. De app koppelt een **Ray-Ban Meta (Gen 1 en Gen 2)** via **Meta Wearables Device Access Toolkit 1.0** (`MWDATCore` + `MWDATCamera`) aan het bestaande `/inspectie`-formulier.

Fernando kan daardoor 100% hands-free werken: iPhone in de broekzak, live brilcamera, foto vanaf de bril, brilmicrofoon, open-ear speakers en tikbediening.

Alle zichtbare teksten zijn Nederlands (`nl-BE`).

## Wat de app doet

1. Je genereert op `/inspectie` een kortlevende koppelingscode.
2. De iOS-app wisselt die code in voor een Bearer-token.
3. Dosy haalt de inspectie en alle rubrieken op.
4. Per rubriek spreekt Dosy de vraag uit via de bril, luistert via de brilmicrofoon en vult PreDos aan.
5. Bij visuele rubrieken, of na `kijk mee` / `maak foto`, gaat een live frame of brilfoto mee voor beeldanalyse.

Spraakcommando’s: `volgende rubriek`, `vorige rubriek`, `ga naar [rubriek]`, `kijk mee`, `maak foto`, `herhaal`, `pauze`, `hervat`, `status`, `rond inspectie af`.

## 1. Account verifiëren in het Meta Wearables Developer Center

Sinds 9 december 2026 is identiteits- en bedrijfsverificatie (IDV/BV) verplicht.

1. Open [https://wearables.developer.meta.com/](https://wearables.developer.meta.com/).
2. Meld je aan en rond **IDV/BV** af tot het account geverifieerd is.
3. Maak of open het project voor PreDos Inspectie Bril.
4. Wijs een **testaccount** aan dat de Ray-Ban Meta en de Meta AI-app gebruikt.
5. Noteer `MetaAppID` en `ClientToken` van het project. Die waarden horen alleen in `Config/Secrets.xcconfig`, nooit in git.

Developer Mode slaat attestatie over als `MetaAppID` leeg of `0` is. Voor testers buiten Developer Mode moeten `MetaAppID`, `ClientToken` en `TeamID` kloppen.

## 2. Developer Mode in de Meta AI-app

1. Installeer de Meta AI-app op de iPhone.
2. Koppel de Ray-Ban Meta (Gen 1 of Gen 2).
3. Ga naar **Instellingen → Jouw bril → Developer Mode** en zet Developer Mode aan.
4. Laat Bluetooth aan. Voor camerastreaming moet de iPhone later het Wi-Fi-netwerk van de bril kunnen joinen.

## 3. MetaAppID, ClientToken en TeamID invullen

```bash
cd ios/PreDosInspectieGlasses
cp Config/Secrets.xcconfig.example Config/Secrets.xcconfig
```

Vul in `Config/Secrets.xcconfig`:

| Sleutel | Bron |
| --- | --- |
| `META_APP_ID` | Wearables Developer Center. `0` mag in Developer Mode. |
| `CLIENT_TOKEN` | Wearables Developer Center. Leeg laten in pure Developer Mode. |
| `DEVELOPMENT_TEAM` | Apple Developer Team ID (Xcode → Signing & Capabilities). |
| `APP_LINK_SCHEME` | `predosinspectie` |
| `APP_LINK_URL` | `predosinspectie://` |

`Secrets.xcconfig` staat in `.gitignore`. Commit alleen het example-bestand.

De callback gebruikt `AppLinkURLScheme` = `predosinspectie://` en het URL-scheme `predosinspectie`. Meta AI stuurt daarna terug met de query `metaWearablesAction`.

## 4. Project openen, Mock Device Kit, installeren op iPhone

Vereisten: Xcode met iOS 17.2 SDK of nieuwer, Swift 5.9+/6, iPhone met iOS 17.2+.

1. Open `ios/PreDosInspectieGlasses/PreDosInspectieGlasses.xcodeproj` in Xcode.  
   Als het project ontbreekt of je `project.yml` wijzigde: `xcodegen generate` in deze map. Zonder XcodeGen: `python3 scripts/generate_xcodeproj.py`.
2. Wacht tot Swift Package Manager `https://github.com/meta/meta-wearables-dat-ios` op **exact 1.0.0** heeft opgelost.
3. Kies je Team onder Signing.
4. **Betaald Apple Developer-team (Wi-Fi-stream):** gebruik scheme `PreDosInspectieGlasses` (Debug of Release). Die variant houdt `HotspotConfiguration` en Wi-Fi-info.
5. **Zonder fysieke bril:** start de app, tik **Mock Device Kit inschakelen**, daarna **Start DeviceSession en live stream**. In de simulator zonder SDK valt de app terug op de ingebouwde simulator-modus. Test tikken, afzetten en pootjes sluiten via Instellingen.
6. **Met Ray-Ban Meta:** installeer de app op de iPhone, registreer bij Meta AI, geef cameratoegang, start de sessie en de stream.
7. Koppel PreDos: open `/inspectie`, tik **Koppel iOS Bril-app (Ray-Ban Meta)**, vul de code in de iOS-app. Standaard-URL: `https://predos-app.vercel.app`.
8. Start of kies een inspectie, tik **Start hands-free inspectie**, stop de iPhone in de zak.

Audio loopt via Bluetooth Hands-Free Profile: `AVAudioSession` gebruikt `.playAndRecord`, `.allowBluetooth`, `.allowBluetoothA2DP` en `.voiceChat` / `.spokenAudio`, met achtergrondmodus `audio`.

## 4b. Gratis Apple ID: Windows, Sideloadly of AltStore

Een gratis Personal Team mag `com.apple.developer.networking.HotspotConfiguration` en `com.apple.developer.networking.wifi-info` niet ondertekenen. Daarom bestaat scheme **`PreDosInspectieGlasses-Sideload`** (configuratie `Sideload`):

- geen Wi-Fi-entitlements;
- `external-accessory` in `UIBackgroundModes`;
- `com.meta.ar.wearable` in `UISupportedExternalAccessoryProtocols`.

Volgens Meta (DAT iOS, issue 276) streamt de camera dan via **Bluetooth Classic**. Beeld is lager in resolutie en fps dan Wi-Fi. Dit pad is voor ontwikkeling; App Store-publicatie blijft uitgesloten.

### Ongesigneerde IPA uit de cloud (geen Mac nodig)

1. **GitHub Actions:** na een merge naar `main` start de workflow **iOS Sideload IPA** automatisch op `macos-latest`. Je kunt ze ook manueel starten via Actions → **iOS Sideload IPA** → **Run workflow** en runner `macos-latest`, `macos-26` of `macos-15` kiezen. Download artefact `PreDosInspectieBril-sideload`.
2. **Codemagic:** koppel deze repo, start workflow **iOS Sideload IPA (unsigned)** (`codemagic.yaml`). Download `PreDosInspectieBril-sideload.ipa`.
3. Lokaal op een Mac: `bash ios/PreDosInspectieGlasses/scripts/build-unsigned-ipa.sh`.

De cloud-build gebruikt `CODE_SIGNING_ALLOWED=NO` en levert `PreDosInspectieBril-sideload.ipa`. Sideloadly of AltStore tekent die IPA daarna met jouw gratis Apple ID.

### Installeren vanaf Windows

1. Installeer [Sideloadly](https://sideloadly.io/) of AltStore, plus iTunes / Apple Devices (Apple Mobile Device Support) zodat Windows de iPhone ziet.
2. Sluit de iPhone aan, tik **Vertrouw** en ontgrendel het toestel.
3. Sleep `PreDosInspectieBril-sideload.ipa` in Sideloadly. Meld je aan met een **gratis Apple ID**. Sideloadly maakt het Personal Team-profiel aan.
4. Open op de iPhone **Instellingen → Algemeen → VPN en apparaatbeheer** en vertrouw de ontwikkelaar.
5. Zet Developer Mode in de Meta AI-app aan, koppel de Ray-Ban Meta, en start de stream in PreDos Inspectie Bril.

Een gratis Apple ID laat de app **7 dagen** werken. Sideload daarna opnieuw. Houd Bluetooth aan. Wi-Fi van de bril is voor deze variant niet nodig.

In Xcode op een Mac met gratis Apple ID: kies scheme `PreDosInspectieGlasses-Sideload`, selecteer je Personal Team, en installeer rechtstreeks op de iPhone.

## 5. Delen met testers via Meta release channels

1. Voeg testers toe aan een release channel in het Wearables Developer Center.
2. Verspreid de iOS-build via TestFlight of een ad-hoc/development-profiel.
3. **App Store:** publicatie wordt voorlopig niet ondersteund. De DAT-SDK gebruikt `ExternalAccessory`, wat tot App Store-weigering leidt door Apple’s MFi-programma en privacy-manifestvereisten. Deel de app daarom via Meta release channels tot Meta en Apple dit pad openzetten.

## Architectuur

- `GlassesBridging` scheidt Meta DAT van de simulator-modus.
- `DATGlassesBridge` gebruikt `Wearables.configure()`, registratie, `checkPermissionStatus(.camera)` / `requestPermission(.camera)`, `DeviceSession` + `AutoDeviceSelector` of `SpecificDeviceSelector`, `addCamera(config:)`, `StreamConfiguration` (`low`/`medium`/`high`, 15/24/30 fps) met fallback, `capturePhoto()` via `photoDataPublisher`, en `StreamState`.
- Brilstatus: don/doff, pootjes open/dicht, sessiepauze na tik.
- `InspectionLoop` voert de Nederlandse hands-free lus uit tegen `/api/inspectie/glasses/...`.

## Info.plist en entitlements

Standaard (`Info.plist`, Debug/Release): `AppLinkURLScheme`, `MetaAppID`, `ClientToken`, `TeamID`, Bluetooth-tekst, `UIBackgroundModes` (`bluetooth-central`, `audio`), lokaal netwerk, `_bonjour._tcp`, microfoon, spraakherkenning. Entitlements: `com.apple.developer.networking.HotspotConfiguration` en Wi-Fi-info voor camerastreaming via Wi-Fi.

Sideload (`Info-Sideload.plist`): dezelfde basis, plus `external-accessory` en `UISupportedExternalAccessoryProtocols` = `com.meta.ar.wearable`. Entitlements-bestand `PreDosInspectieGlasses-Sideload.entitlements` is leeg, zodat een gratis Apple ID kan tekenen.

## Problemen

- Stream start niet (betaald team / Wi-Fi): controleer lokale-netwerktoegang, Hotspot Configuration, en of de pootjes open zijn.
- Stream start niet (gratis Apple ID / Sideload): controleer of je de Sideload-IPA of scheme `PreDosInspectieGlasses-Sideload` gebruikt, of Bluetooth aan staat, en of `external-accessory` plus `com.meta.ar.wearable` in de geïnstalleerde app zitten. Wi-Fi-entitlements ontbreken bewust.
- Geen Meta AI-callback: `AppLinkURLScheme` en `CFBundleURLSchemes` moeten overeenkomen.
- Geen PreDos-koppeling: maak een nieuwe code; oude codes verlopen na tien minuten of na een nieuwe generatie.
