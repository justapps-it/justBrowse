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
