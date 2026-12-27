# predos-iot

Deze repository bouwt **PreDos Inspectie Bril** (`PreDosInspectieBril-sideload.ipa`) voor **Ray-Ban Meta** in combinatie met **PreDos**.

GitHub Actions compileert de ongesigneerde IPA gratis op `macos-latest`. Na een merge naar `main` start die build automatisch wanneer `ios/PreDosInspectieGlasses/` of de workflow wijzigt. Je kunt ze ook manueel starten via **Actions → iOS Sideload IPA**, en daar desgewenst runner `macos-latest`, `macos-26` of `macos-15` kiezen. Download daarna het artefact `PreDosInspectieBril-sideload` en sideload de IPA met **Sideloadly** en een **gratis Apple ID**. Als de GitHub-wachtrij vol zit, kan Codemagic dezelfde IPA bouwen via `codemagic.yaml` (workflow **iOS Sideload IPA (unsigned)**).

De iOS-broncode staat in [`ios/PreDosInspectieGlasses/`](ios/PreDosInspectieGlasses/). Echte Meta-tokens horen alleen in het lokale bestand `Config/Secrets.xcconfig` en nooit in git.
