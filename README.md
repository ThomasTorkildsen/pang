# Pang

Ta opp det du peker på mens du forklarer en oppgave. Pang ligger i menylinjen på Macen og kopierer klippet når du stopper.

## Kom i gang

1. Åpne Pang. Velg **Hele skjermen** for skjermen der pekeren er, eller **Velg vindu** for å velge ett nettleservindu ved hvert opptak.
2. Gå til nettsiden og trykk **Ctrl + Tilvalg + R** (⌃⌥R). Gi Macen tilgang til mikrofon og skjermopptak når den spør. Åpne Pang på nytt hvis macOS ber om det.
3. Vent til tidtakeren vises. Snakk, pek og klikk. Mikrofonen bruker standardinngangen på Macen. Programlyd tas ikke opp.
4. Trykk **⌃⌥R** igjen. Vent på **Video kopiert** og lim inn med **⌘V** hos agenten. Du velger selv når du sender.

Hvis snarveien er opptatt, prøver Pang **⌃⌥⌘R**. Knappen viser hvilken snarvei som er tilgjengelig. Klikk på sirkelen i menylinjen for å åpne Pang. Fra menyen **…** kan du velge **Start ved innlogging**.

## Når agenten bare tar imot tekst

Pang legger både en fil og en filsti på utklippstavlen. Mottakeren bestemmer hva som limes inn. Hvis innlimingen blir avvist, trykk **Kopier filsti** i Pang og lim inn på nytt. Dette fungerer for en agent som har tilgang til filene på Macen og kan lese video. En nettjeneste trenger at du legger ved selve filen og at den støtter video.

Trykk på **Siste opptak** for å kontrollere bilde og lyd. Mappeknappen åpner alle klippene.

## Lagring og personvern

- Pang lagrer MP4-filer i `~/Movies/Pang`. Opptakene blir liggende til du selv fjerner dem. Pang laster ikke opp filer.
- Ved opptak av hele skjermen kan varsler og andre åpne vinduer bli med. Bruk **Velg vindu** når du bare vil dele nettleseren.
- Mikrofonen kan slås av før opptak. Hvis Macen avviser tilgang, se **Systeminnstillinger → Personvern og sikkerhet**.
- Et opptak som avbrytes før filen er ferdig, kan ligge igjen som en skjult fil i samme mappe. Trykk **⌘⇧.** i Finder for å vise skjulte filer.

## Bygg og installer

Krever macOS 15 eller nyere og Apple Command Line Tools med macOS 15 SDK eller nyere. Ingen eksterne pakker.

```sh
./Scripts/build.sh --install
```

Kommandoen bygger for denne Macen, signerer lokalt, installerer i `~/Applications/Pang.app` og åpner appen. Avslutt en kjørende Pang før du installerer på nytt. macOS kan be om tilgang igjen etter en ny bygging. Bruk `./Scripts/build.sh` for bare å bygge i `.build/`.

Pang bruker SwiftUI og AppKit, en systemomfattende hurtigtast og ScreenCaptureKit. Skjermopptaket bruker H.264, opptil 24 bilder i sekundet og inntil 1920 piksler på lengste side.

## Lisens

Pang er åpen kildekode under [MIT-lisensen](LICENSE).
