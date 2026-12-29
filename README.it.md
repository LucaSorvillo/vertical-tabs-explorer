# <img src="docs/assets/icon-128.png" alt="" width="40" height="40"> Vertical Tabs for File Explorer

**Schede verticali come in Chrome per Esplora file di Windows 11**, con una barra delle cartelle come la barra
dei segnalibri di Chrome (con i gruppi), il ripristino delle finestre, i colori delle schede e
<kbd>Ctrl</kbd>+<kbd>Maiusc</kbd>+<kbd>T</kbd>.

[English](README.md) · **Italiano** · [Sito](https://lucasorvillo.github.io/vertical-tabs-explorer/?lang=it) ·
[Download](https://github.com/LucaSorvillo/vertical-tabs-explorer/releases/latest)

![Esplora file con le schede in una colonna a sinistra e una barra delle cartelle in alto](docs/assets/explorer-hero.png)

VTabsExplorer è una piccola app nella tray per Esplora file. Alcune funzioni lavorano del tutto dall'esterno:

- ricorda le finestre e le schede e le riapre;
- <kbd>Ctrl</kbd>+<kbd>Maiusc</kbd>+<kbd>T</kbd> riapre le schede chiuse, e il menu della tray elenca le finestre chiuse;
- le cartelle aperte da altri programmi arrivano in una scheda;
- nelle cartelle lunghe compare un pulsante "Torna su".

Le **schede verticali** e la **barra delle cartelle** vanno oltre: mentre l'app è aperta, un modulo caricato in
Esplora file trasforma la barra delle schede in una colonna e il riquadro di spostamento in una barra. Sotto
restano le schede, i menu e i comandi di Esplora file.

> [!NOTE]
> L'app parla la lingua di Windows: italiano se la lingua di visualizzazione di Windows è l'italiano,
> altrimenti inglese. Lo stesso vale per l'installazione. Gli screenshot mostrano Windows in inglese.

## Funzioni

### Schede verticali

![Cambio di scheda e riordino](docs/assets/explorer-tabs.gif)

- **Una colonna dalla cima della finestra**, come le schede verticali di Chrome ed Edge. La riga del titolo,
  rimasta vuota, si nasconde: la barra degli indirizzi sale accanto ai pulsanti della finestra, e i pulsanti
  sono alti quanto la barra degli indirizzi.
- **Una cornice unica intorno alla cartella.** La barra degli indirizzi e la barra dei comandi prendono il
  colore della barra del titolo, lo stesso della colonna.
- **Lo stesso aspetto delle schede di Esplora file**: icona e titolo, con il carattere e i colori originali.
  Segue il tema chiaro e scuro.
- **Clic** per cambiare scheda, **clic centrale** o **X** per chiudere, **+** per una scheda nuova.
- **Si riordinano trascinando.** Si spostano anche le schede vere.
- **Clic destro**: il menu della scheda di Esplora file (chiudi, chiudi le altre, chiudi quelle a destra,
  duplica), più **Colore scheda**.
- **Si comprime** in sole icone con il pulsante in alto. **Si allarga** trascinando la linea divisoria (doppio
  clic per tornare alla misura iniziale). Larghezza e stato valgono per tutte le finestre.

| Colori delle schede | Colonna compressa |
| --- | --- |
| ![Il menu "Colore scheda"](docs/assets/explorer-tab-color.png) | ![La colonna compressa ed espansa](docs/assets/explorer-collapse.gif) |

I **colori delle schede** sono quelli dei gruppi di schede di Chrome. Il colore appartiene alla scheda, non
alla cartella: la segue quando la si sposta o quando si passa a un'altra cartella. Si salva con la sessione e
torna con lei e con <kbd>Ctrl</kbd>+<kbd>Maiusc</kbd>+<kbd>T</kbd>.

### Barra delle cartelle, con i gruppi come le cartelle dei segnalibri di Chrome

![Gruppi: clic, passaggio a un altro gruppo, sottogruppo, apertura di una cartella](docs/assets/explorer-groups.gif)

Il riquadro di spostamento diventa una barra sotto la barra dei comandi, come la barra dei segnalibri di
Chrome. Funziona con o senza le schede verticali.

- **Le stesse voci del riquadro di spostamento**, nello stesso ordine e con le stesse icone: Home, Galleria,
  OneDrive, le cartelle di Accesso rapido, Questo PC, Rete, Linux... Le voci che non ci stanno finiscono
  nell'elenco **»**.
- **Clic** apre la cartella nella scheda attuale. **Clic centrale** (o <kbd>Ctrl</kbd>+clic) la apre in una
  scheda nuova.
- **Clic destro** mostra il **menu di Windows 11**, lo stesso del riquadro di spostamento, con "Mostra altre
  opzioni" per il menu classico.
- **Le cartelle di Accesso rapido si riordinano trascinandole.** L'ordine è quello di Windows: lo seguono il
  riquadro di spostamento, la Home e il menu dell'icona sulla barra delle applicazioni.
- **Trascina una cartella da Esplora file** (o dal desktop, o da un altro programma) **sulla barra** per
  aggiungerla ad Accesso rapido proprio lì, come un link lasciato sulla barra dei segnalibri di Chrome.
  Lasciala al centro di un gruppo per metterla nel gruppo, oppure fermati un attimo sul gruppo: il suo elenco
  si apre, e la cartella si lascia esattamente dove si vuole, anche in un sottogruppo (lo stesso per
  l'elenco "»"). I file non vengono accettati, e la cartella non viene né spostata né copiata. Windows
  elenca al massimo 50 cartelle di Accesso rapido, e la barra mostra le stesse.
- **Gruppi**: raccolgono cartelle e altri gruppi, uno dentro l'altro senza limiti.
  - Un clic su un gruppo apre il suo elenco. Con un elenco aperto, passando su un altro gruppo si apre subito
    il suo, come in Chrome. Con **Apri i gruppi al passaggio del mouse** nel menu della tray (spenta di norma),
    basta fermarsi un attimo su un gruppo per aprire il suo elenco senza clic; si chiude quando il puntatore lascia
    la barra e l'elenco.
  - Il clic centrale su un gruppo apre tutte le sue cartelle in schede nuove.
  - Il clic destro su un gruppo offre "Apri tutte", "Nuovo gruppo…", "Rinomina…" ed "Elimina gruppo".
  - I gruppi esistono solo nella barra: le cartelle restano in Accesso rapido.
- Spegnendo il riquadro di spostamento (**Visualizza** › **Mostra** › **Riquadro di spostamento**) si nasconde
  anche la barra.

| Gruppi annidati | Clic destro su una cartella |
| --- | --- |
| ![Un gruppo con un sottogruppo aperto](docs/assets/explorer-groups.png) | ![Il menu di Windows 11 su una cartella della barra](docs/assets/explorer-context-menu.png) |

**Trascina una cartella su un gruppo** e fermati un attimo: il gruppo si apre, e la cartella si lascia
esattamente dove si vuole. Vale dalla barra, dall'elenco di un gruppo, da un gruppo all'altro e per le
cartelle trascinate da Esplora file.

![Una cartella trascinata dentro un gruppo](docs/assets/explorer-drag-group.gif)

### Le finestre e le schede tornano

Esplora file dimentica tutto quando lo si chiude, si riavvia o si riavvia il PC. VTabsExplorer ricorda la
sessione di continuo:

- ogni finestra, le sue schede **nell'ordine**, la scheda attiva, i colori delle schede;
- la **posizione e la dimensione** di ogni finestra, anche ingrandita.

Riaprendo Esplora file, le finestre tornano:

- Se Esplora file si apre sulla cartella iniziale, quella finestra diventa la prima della sessione e le altre
  si riaprono dov'erano.
- Se un programma apre una cartella precisa ("Mostra nella cartella"), quella resta la scheda attiva e le schede
  della sessione si aggiungono accanto.
- Se apri Esplora file subito dopo un riavvio, prima che l'app sia partita, le schede tornano appena parte.

Il Pannello di controllo non fa parte della sessione: aprirlo o chiuderlo non cambia mai le tue schede.

Ogni finestra **compare già completa**: resta invisibile mentre si costruiscono le sue schede, poi appare tutta
insieme (circa 0,3 s in più per ogni scheda in più). Le cartelle che non esistono più vengono saltate. **Riapri
ora l'ultima sessione** nel menu della tray riporta tutto quando lo si chiede.

### Riapri le schede chiuse (<kbd>Ctrl</kbd>+<kbd>Maiusc</kbd>+<kbd>T</kbd>)

![Una scheda chiusa e riaperta](docs/assets/explorer-reopen.gif)

Come nel browser: la scheda chiusa torna **al suo posto**, con il suo colore, e diventa quella attiva (con le
schede verticali accese; altrimenti torna in fondo all'elenco delle schede). Se si è chiusa un'intera finestra,
torna tutta la finestra, con tutte le sue schede. Premendo di nuovo si va a ritroso, fra le ultime 25 schede e le
ultime 15 finestre. La cronologia resta anche riavviando Esplora file, l'app o il PC.

La scorciatoia si prende solo mentre è attiva una finestra di Esplora file, quindi resta libera per gli altri
programmi (il browser, per esempio).

### Scegli da un elenco la finestra da riaprire

![L'elenco delle finestre chiuse di recente nel menu della tray](docs/assets/explorer-closed-windows.png)

**Finestre chiuse di recente** nel menu della tray elenca le ultime 15 finestre chiuse, la più recente in alto,
come il menu della cronologia di Chrome. Ogni riga dice quante schede aveva la finestra, i nomi delle sue
cartelle (prima quella della scheda attiva) e quando è stata chiusa. Un clic riapre tutta la finestra: schede,
scheda attiva, colori, posizione e dimensione.

- Le finestre già aperte restano come sono. Con Esplora file chiuso si apre solo la finestra scelta, e le altre
  restano nell'elenco.
- Dopo un riavvio del PC, nell'elenco ci sono anche le finestre dell'ultima sessione, finché Esplora file non le
  riporta.
- Una finestra con la sola cartella iniziale di Esplora file non compare: non c'è niente da riaprire.

### Le cartelle aperte da altri programmi arrivano in una scheda

Quando un altro programma apre una cartella mentre Esplora file è aperto, la cartella arriva in una **scheda
nuova** della finestra usata per ultima, come i link in Chrome. Vale per i pulsanti "Mostra nella cartella", i
collegamenti sul desktop e la ricerca di Start. Se il programma voleva mostrare un file, il file è selezionato.

<kbd>Ctrl</kbd>+<kbd>N</kbd>, "Apri in una nuova finestra", <kbd>Win</kbd>+<kbd>E</kbd> e l'icona sulla barra
delle applicazioni aprono comunque finestre nuove.

### Torna su

![Il pulsante "Torna su"](docs/assets/explorer-back-to-top.gif)

Quando una cartella scorre verso il basso, in basso a destra compare sfumando un pulsante tondo con la freccia.
Un clic riporta all'inizio senza togliere il fuoco a Esplora file.

## Requisiti

- Windows 11 a 64 bit (x64), 22H2 o successivo (l'Esplora file con le schede).
- Sviluppato e provato su Windows 11 26H2 (build 26300). Le schede verticali e la barra delle cartelle si
  appoggiano all'interfaccia interna di Esplora file: un aggiornamento di Windows potrebbe romperle. Vedi
  [Sicurezza](#sicurezza) e [Limiti](#limiti).

## Installazione

1. Scarica `VTabsExplorer-<versione>-setup.exe` dall'[ultima release](https://github.com/LucaSorvillo/vertical-tabs-explorer/releases/latest).
2. Avvialo. Non servono diritti di amministratore: si installa in `%LOCALAPPDATA%\Programs\VTabsExplorer`.
   Come l'app, l'installazione segue la lingua di Windows (italiano o inglese), e propone di:
   - avviare l'app con Windows (serve a riaprire le cartelle dopo un riavvio);
   - attivare le schede verticali;
   - attivare la barra delle cartelle.
3. L'app parte nell'area di notifica (tray). Le schede verticali e la barra delle cartelle compaiono subito
   nelle finestre di Esplora file.

> [!IMPORTANT]
> L'installer non ha ancora una [firma digitale](#firma-digitale-code-signing-policy), quindi Windows SmartScreen può
> mostrare "PC protetto da Windows". Fai clic su **Ulteriori informazioni** › **Esegui comunque**. Per le schede verticali
> e la barra delle cartelle, l'app carica un modulo dentro Esplora file: qualche antivirus potrebbe segnalarlo. Il
> codice sorgente è tutto qui: GitHub ne ricava i file di ogni release, e puoi compilarlo anche da te.

## Aggiornamenti

![La finestra che propone una versione nuova](docs/assets/explorer-update.png)

Quando parte, l'app controlla se c'è una versione nuova. Se c'è, una finestra dice le novità e chiede:

- **Aggiorna ora** scarica la versione nuova (circa 2,5 MB) e la installa. L'app riparte da sola, e una notifica
  conferma la versione. Le finestre di Esplora file restano aperte: le schede verticali e la barra delle cartelle spariscono
  per qualche secondo, poi tornano.
- **Più tardi** (o la X) chiude la finestra. L'app lo richiede al prossimo avvio. Fino ad allora la prima voce del menu
  della tray è **Aggiorna alla versione …**.

La finestra non toglie la tastiera a quello che stai facendo, e aspetta se c'è un programma a schermo intero. Se non
vuoi il controllo, spegni **Controlla gli aggiornamenti all'avvio** nel menu della tray.

Un aggiornamento parte solo se è quello pubblicato: ogni release ha una descrizione firmata del suo installer, e l'app
controlla quella firma e l'impronta SHA-256 del file prima di avviarlo.

Le versioni fino alla 1.7.0 non hanno il controllo. Si aggiornano a mano, un'ultima volta: basta avviare l'installer
dell'[ultima release](https://github.com/LucaSorvillo/vertical-tabs-explorer/releases/latest). Se poi un avviso dice che
nelle finestre aperte ci sono ancora le schede verticali di prima, riavvia una volta il PC (o Esplora file).

## Uso

Tutto è nel menu della tray (clic destro sull'icona):

![Menu della tray](docs/assets/explorer-tray-menu.png)

| Voce del menu | Predefinito |
| --- | --- |
| Aggiorna alla versione … | (quando ce n'è una nuova) |
| Riapri le cartelle all'apertura di Esplora file | attiva |
| Riapri ora l'ultima sessione | (quando non ci sono finestre aperte) |
| Finestre chiuse di recente | (quando ce ne sono) |
| Pulsante «Torna su» nella vista dei file | attiva |
| Riapri la scheda chiusa con Ctrl+Maiusc+T | attiva |
| Cartelle aperte da altri programmi in una scheda (come Chrome) | attiva |
| Schede verticali (colonna a sinistra) | scelta nell'installazione |
| Riquadro di spostamento in alto (barra delle cartelle) | scelta nell'installazione |
| Apri i gruppi al passaggio del mouse, senza clic (barra delle cartelle) | spenta |
| Avvia con Windows | scelta nell'installazione |
| Controlla gli aggiornamenti all'avvio | attiva |
| Apri cartella impostazioni e log | |
| Esci | |

Con Windows in un'altra lingua le voci sono in inglese, come nell'immagine.

Spegnendo le schede verticali o la barra delle cartelle tornano subito la normale barra delle schede e il
riquadro di spostamento di Esplora file. **Esci** toglie l'app da Esplora file del tutto: ogni finestra aperta
torna subito normale, e dell'app non resta caricato niente. Tutto torna, colori delle schede compresi, quando
riapri l'app.

L'app accetta anche alcune opzioni da riga di comando: `--restore-now`, `--reopen-tab`, `--exit`.

## Sicurezza

Il modulo che disegna le schede verticali e la barra delle cartelle lavora dentro `explorer.exe`, che ospita
anche la barra delle applicazioni e il desktop. Per questo:

- Ogni gestore di eventi è protetto, e nessuna eccezione esce dal codice del modulo.
- L'app nella tray sorveglia ogni processo di Esplora file con il modulo. Se uno termina con un codice di
  errore, le schede verticali e la barra delle cartelle vengono **sospese subito**: un avviso lo dice, e il
  modulo non viene più caricato finché non si riattiva la funzione dal menu della tray.
- **Esci** scarica il modulo: prima rimette tutto quello che ha cambiato in Esplora file (finestre, agganci, i
  suoi thread), ed esce solo quando niente di suo è ancora in uso. Se qualcosa lo è (per esempio un menu della
  barra ancora aperto), aspetta e riprova. Spegnere una funzione rimette solo l'interfaccia normale di Esplora
  file. Anche un aggiornamento entra subito in funzione: l'installazione chiude l'app, il modulo vecchio esce,
  quello nuovo entra.

Ripristino della sessione, <kbd>Ctrl</kbd>+<kbd>Maiusc</kbd>+<kbd>T</kbd>, elenco delle finestre chiuse, cartelle in
una scheda e "Torna su" non caricano nulla dentro Esplora file.

## Privacy

- L'app non manda niente che riguardi te, i tuoi file o le tue cartelle: niente telemetria, nessun account. Usa la rete solo
  per gli aggiornamenti: quando parte chiede a GitHub qual è l'ultima versione, dicendogli solo il nome e la versione
  dell'app, e scarica l'installer se scegli **Aggiorna ora**. GitHub vede l'indirizzo IP, come per ogni download. Il
  controllo si spegne dal menu della tray, e allora l'app non fa nessun collegamento.
- Non legge mai il contenuto dei file. Salva i percorsi delle cartelle, perché le servono per riaprire le
  finestre.
- Tutto resta in `%LOCALAPPDATA%\VTabsExplorer`:
  - `settings.ini`: le opzioni del menu della tray, larghezza e stato della colonna.
  - `session.txt`: le finestre aperte (cartelle delle schede, posizioni, colori delle schede).
  - `closed.txt`: le ultime 25 schede e le ultime 15 finestre chiuse (percorsi delle cartelle, e quando sono state
    chiuse).
  - `navbar-groups.json`: i gruppi della barra delle cartelle.
  - `colors\`: i colori delle schede scambiati tra l'app e il modulo.
  - `logs\`: i registri diagnostici. Contengono percorsi di cartelle: controllali prima di allegarli a una
    segnalazione.
  - `runtime\`: una copia del modulo caricato in Esplora file, così l'app si può aggiornare anche con Esplora
    file aperto.
  - `update\`: l'installer di una versione nuova, solo mentre si scarica e si installa.
  - `tray-exited.txt`: c'è solo mentre l'app è chiusa con **Esci**, perché le finestre aperte sappiano di tornare
    normali.

## Firma digitale (code signing policy)

Le release non hanno ancora una firma digitale. L'idea è farle firmare dalla SignPath Foundation, che lo fa gratis per i
progetti open source. Se il progetto viene accettato: firma digitale gratuita fornita da [SignPath.io](https://signpath.io/),
certificato della [SignPath Foundation](https://signpath.org/).

- **Che cosa si firma**: l'app, il suo modulo e l'installer, e solo quelli che
  [GitHub Actions](https://github.com/LucaSorvillo/vertical-tabs-explorer/actions/workflows/build.yml)
  compila dal codice sorgente di questo repository. I file di ogni release dalla 1.8.1 sono fatti così.
- **Chi scrive, controlla e approva**: [LucaSorvillo](https://github.com/LucaSorvillo). Le modifiche proposte da altri si
  controllano prima di farle entrare, e ogni release si approva a mano prima della firma.
- **Privacy**: vedi [Privacy](#privacy). L'unico collegamento che fa l'app è il controllo degli aggiornamenti descritto lì,
  e si può spegnere.

## Come funziona

`VTabsExplorer.exe` segue finestre e schede di Esplora file dall'esterno, con le interfacce COM della shell
(`IShellWindows`, `IWebBrowser2`). Le salva e ricostruisce finestre e schede quando serve. Mentre una finestra
si ricostruisce è "velata": resa trasparente con opacità zero, resta sulla barra delle applicazioni ma non si
vede finché tutte le sue schede non sono pronte.

Per le schede verticali e la barra delle cartelle carica `VTabsExplorerMod.dll` dentro `explorer.exe`
(`CreateRemoteThread` + `LoadLibraryW`). Dentro Esplora file, il modulo trova la barra delle schede WinUI 3 di
ogni finestra agganciando alcuni metodi virtuali del runtime XAML, senza l'API di diagnostica XAML. Poi
costruisce la colonna e la barra in sue isole XAML. La colonna è legata alle schede di Esplora file, e la barra
legge le stesse voci del riquadro di spostamento. `IAutomaticDestinationList` tiene l'ordine delle cartelle di
Accesso rapido allineato con Windows. Il menu di Windows 11 si apre con lo stesso componente che usa il
riquadro di spostamento.

I dettagli sono in [ARCHITECTURE.md](ARCHITECTURE.md) (in inglese). Le note di sviluppo complete, in italiano,
sono in [DESIGN-NOTES.it.md](DESIGN-NOTES.it.md).

## Compilazione

Servono:

- Windows 11 x64.
- Visual Studio 2022 o successivo con **Sviluppo di applicazioni desktop con C++**: MSVC x64, Windows SDK
  con C++/WinRT, CMake e Ninja (tutti compresi nel carico di lavoro).
- [Inno Setup 6](https://jrsoftware.org/isinfo.php), solo per l'installer.

```powershell
.\build.ps1                     # Release in build\bin (riavvia l'app nella tray se è aperta)
.\build.ps1 -Config Debug       # versione di debug
.\build.ps1 -Installer          # Release, più l'installer in dist\
```

La prima compilazione scarica da nuget.org i pacchetti ufficiali del Windows App SDK e di WebView2 (circa 100 MB), ne
controlla l'impronta SHA-256 e tiene solo i metadati (`.winmd`), da cui genera le proiezioni C++/WinRT. Nessun file di
Microsoft viene copiato nel repository. [GitHub Actions](.github/workflows/build.yml) compila ogni modifica nello stesso modo.

Una copia compilata da te non controlla gli aggiornamenti, e nel suo menu l'opzione non c'è: lo fa solo quella installata.

`tools\test\Run-Tests.ps1` e gli script in `tools\test\vertical-tabs` sono i test automatici. Mettono l'app in
una modalità di prova che considera solo le finestre aperte dai test sulle loro cartelle di prova; i test delle
schede verticali lavorano anche in un processo `explorer.exe` separato. Le tue finestre non vengono toccate.

## Disinstallazione

**Impostazioni** › **App** › **App installate** › **Vertical Tabs for File Explorer** › **Disinstalla**. La
disinstallazione chiude l'app nella tray, quindi le finestre aperte tornano subito alle schede normali di
Esplora file, e chiede se eliminare anche impostazioni e dati salvati.

## Limiti

- Le schede verticali e la barra delle cartelle dipendono da come è costruito dentro Esplora file, che un
  aggiornamento di Windows può cambiare. Se qualcosa non va, spegni la funzione dal menu della tray e
  [apri una segnalazione](https://github.com/LucaSorvillo/vertical-tabs-explorer/issues) indicando la versione
  di Windows (<kbd>Win</kbd>+<kbd>R</kbd> › `winver`).
- Solo x64.

## Vedi anche

[Vertical Tabs for Notepad](https://github.com/LucaSorvillo/vertical-tabs-notepad/blob/main/README.it.md): le
stesse schede verticali per il Blocco note di Windows 11.

## Licenza

[MIT](LICENSE). Questo progetto non è affiliato a Microsoft né approvato da Microsoft. Windows ed Esplora file
sono marchi di Microsoft Corporation.
