# Limiti di just browse

Cose che il linguaggio o il sistema oggi non permettono. Sono lette nei
sorgenti (`system/libs`, `system/apps/justscript`, `system/kernel`), non
provate su justOS.

- **Invio non fa nulla.** In un `input` sposta solo il focus
  (`view.rs`): serve il pulsante `Go`.
- **"Loading…" si vede appena.** justOS sfuma ogni cambio di vista in 180 ms;
  il timer parte dopo 30 ms e `http.get` blocca la finestra con la schermata
  nuova a circa un terzo della dissolvenza. Con `period()` a 200 si vedrebbe
  intera, al costo di 170 ms per caricamento.
- **La finestra è bloccata durante la richiesta.** Niente annullamento,
  avanzamento o timeout scelto dal programma.
- **Redirect invisibili.** Il kernel li segue ma non dice l'indirizzo finale:
  i link relativi si risolvono rispetto a quello richiesto.
- **Solo UTF-8.** Il corpo è convertito dal sistema: pagine Latin-1 perdono
  le lettere accentate. Niente immagini né altri dati binari.
- **Lo scorrimento non si controlla da programma.** Niente `#ancora`. Torna in
  cima perché la schermata di caricamento è corta; cambiando scheda la
  posizione resta quella di prima.
- **La barra scorre via con la pagina.** Uno `scroll` vuole un'altezza fissa e
  il programma non conosce quella della finestra.
- **`row` non va a capo.** Le righe di pulsanti dei link sono stimate dalla
  lunghezza del testo, per una finestra larga 1000. Più stretta, si schiacciano.
- **Un link non si può cliccare dentro il testo**: sta sotto, come pulsante.
- **`input` con `stretch`** si prende tutto lo spazio rimasto nella riga:
  quello che segue sparisce. La barra usa una larghezza fissa (540).
- **Spazi iniziali persi.** Il motore di testo di justOS li toglie a inizio
  riga: nei blocchi `pre` sono sostituiti con spazi unificatori (U+00A0).
- **Caratteri mancanti** (provato col motore grafico di justOS sul computer):
  cinesi, `⚠`, `⌘`, tratti a riquadro diventano `?`.
- **Traduzioni di sistema.** justOS passa ogni testo per il suo catalogo: una
  riga di pagina identica a una voce potrebbe uscire tradotta.

## Trovati provando siti veri (dal computer, non da justOS)

- **DuckDuckGo può chiedere un CAPTCHA.** `html.duckduckgo.com` ha risposto 202
  con un test "scegli le anatre", fatto di immagini: non si può risolvere. Da
  un'altra rete può andare diversamente, non è provato.
- **Wikipedia limita le richieste per IP.** Ha risposto 429 finché il browser
  non si è identificato come `justbrowse/0.1`.
- **La vista lettura è una stima.** Mostra `<main>` se c'è e toglie le liste di
  link prima del primo paragrafo lungo. `Show full page` mostra tutto.
- **"Find" filtra i blocchi** che contengono il testo: non può evidenziare né
  scorrere fino al punto.
- **Pagine molto dense** (550 KB di testo e link) richiedono circa 0,2 s: è il
  costo della macchina virtuale.

## just web su justOS

Il browser di sistema di justOS è Point (just browse): i link si aprono lì.
just web è un'app a parte. Provato in QEMU con pagine locali, non su un computer vero. L'HTTPS verso siti
veri da justOS non è stato provato.

- **JavaScript**: motore QuickJS. Ogni esecuzione è fermata dopo 2 secondi e
  l'ora locale è UTC. Valgono anche i limiti del JavaScript scritti sopra.
- **Immagini PNG, JPEG, GIF, WebP e SVG** (`justimage`). Degli SVG non si
  disegnano testo, ritagli, maschere, filtri, tratteggi e immagini incluse. Un
  `<svg>` scritto dentro l'HTML non si vede.
- **La pagina è larga 1000** e viene rimpicciolita se la finestra è più stretta.
  Le unità `vh` e le media query di altezza contano una finestra alta 700,
  qualunque sia quella vera.
- **Moduli**: un `select` passa all'opzione successiva a ogni clic (niente
  menu); `reset` non fa nulla.
- **Immagini che non si caricano**: non compare il testo alternativo.
- **Caratteri**: con le grazie, il greco e il cirillico ripiegano su un altro
  carattere; diversi simboli rari mancano.
- **Aprire un link dal sistema** con just web non è stato provato.
- **Le larghezze del testo sono stimate** da tabelle per Allo: a volte lo spazio
  tra le parole è un po' più largo o più stretto del normale.
- **La modalità completa** apre Firefox (nel Negozio di justOS); se non è installato, lo dice e basta.
- **I file di una pagina si scaricano uno alla volta.** justOS riusa la
  connessione; dal computer, dietro un proxy, justScript ne apre una per file
  (un limite della libreria `ureq`) e le pagine con molti fogli di stile sono
  più lente.
- **Tempi misurati**: una pagina di prova molto lunga si disegna in 4,2 s in
  QEMU senza accelerazione, contro 0,27 s sul computer. Su un computer vero con
  justOS non è stato misurato niente.
