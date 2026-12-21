<p align="center"><img src="logo.svg" width="200" alt="Intonaco: un pezzo di muro su un pavimento a scacchi, a sinistra i mattoni nudi, a destra l'intonaco fresco fino al bordo della giornata, e una cazzuola posata a terra, a puntini"></p>

# Intonaco

Emacs come lo si vuole: com'è fatto a vedersi, e come si usa con gli strumenti di tutti. È fatto per
chi arriva da Neovim e dal modo di lavorare di Primeagen: un Emacs che resta acceso, una
ricerca che non fa aspettare, uno schermo senza ornamenti, i colori di Ocra. Non rifà Neovim dentro
Emacs: ne prende le idee e le realizza in Lisp.

L'intonaco è lo strato di calce su cui si dipinge l'affresco: si stende fresco, una giornata alla
volta, sopra i mattoni. [Scalpello](https://github.com/avit-io/scalpello)
parte da qui e ci aggiunge il suo motore, scritto in [bottega](https://github.com/avit-io/bottega):
chi vuole solo l'Emacs prende l'intonaco.

## Il libricino

Chi apre Emacs per la prima volta trova in [`libro/`](libro/README.org), e sul sito
<https://avit-io.github.io/intonaco/>, *Sotto l'intonaco*: dodici
capitoli brevi, in Org, sul modello di Emacs (il ciclo dei comandi, i buffer e le finestre, le
tabelle dei tasti, i modi, le domande che Emacs sa rispondere su sé stesso) un programma per il
primo mese e [una giornata di lavoro](libro/12-giornata.org), gesto per gesto. Non è un elenco di tasti: è ciò da cui i tasti si ricavano. Si legge dentro Emacs, dove
ogni esempio si valuta con `C-c C-c`; le risposte scritte sotto gli esempi le ha calcolate un Emacs
con Intonaco caricato, e un test controlla che siano ancora quelle.

## Installarlo con Nix

Serve [Nix](https://nixos.org) con i flake.

```
nix run github:avit-io/intonaco              # Emacs, già pronto, nel terminale
nix run github:avit-io/intonaco#session      # un frame sull'Emacs che resta acceso
nix profile install github:avit-io/intonaco  # per tenerlo
```

`intonaco-session` apre un frame sul daemon, e lo avvia se non c'è: un Emacs solo, che tiene i
buffer, i terminali e gli agenti. Chiuso il terminale, il daemon resta; il terminale che si riapre
ritrova i suoi tab e le sue finestre. Non serve tmux. Va bene anche come `EDITOR`: da un terminale
dentro Emacs apre il file nel frame che c'è.

Con home-manager, sulla macchina di lavoro:

```nix
{
  inputs.intonaco.url = "github:avit-io/intonaco";
  # …
  home-manager.users.me = {
    imports = [ intonaco.homeManagerModules.default ];
    programs.intonaco.enable = true;   # gui = true per l'Emacs con le finestre
    programs.intonaco.daemon = true;   # il daemon lo avvia la macchina, con l'ambiente di login
  };
}
```

Su NixOS, o in un nixpkgs proprio, c'è l'overlay: `intonaco.overlays.default` dà `pkgs.intonaco`
(il terminale) e `pkgs.intonaco-gui`.

Tutto ciò da cui dipende è fissato in `flake.lock`: nixpkgs (Emacs e i suoi pacchetti, Racket per
racket-mode), di bottega solo Ocra, la tavolozza dei colori, e [Sinopia](https://github.com/avit-io/sinopia),
la libreria con cui si scrivono i comandi (capitolo 11 del libro). La configurazione sta nello store, in
sola lettura; lo stato (la cronologia, le copie, le cache) va in `$XDG_STATE_HOME/intonaco`.

Senza Nix si clona il repository in `~/.config/emacs`: i pacchetti arrivano da ELPA e MELPA al primo
avvio, nell'ultima versione e non fissati (Sinopia dal suo repository); la tavolozza di Ocra si trova in un clone di bottega
accanto, `../bottega`. `bin/intonaco-session` è uno script di shell: basta averlo nel `PATH`.

## I tasti

I tasti di Emacs restano al loro posto, e dove Intonaco ha un comando migliore è il comando a
cambiare, non il tasto. Ciò che Emacs non ha sta su `C-c` e una lettera, che Emacs riserva a chi lo
configura. Dopo un prefisso, mezzo secondo di esitazione mostra che cosa contiene.

| | |
|---|---|
| `C-x p f`, `C-x p g`, `C-x C-j` | trovare un file, cercare nel progetto, la cartella |
| `C-c l a`, `C-c l r`, `C-c l f` | il linguaggio: azioni, rinominare, formattare (eglot) |
| `C-c r`, `C-c q` | le ricette del progetto, il quaderno |
| `C-x t RET`, `C-x t 0` | un tab per nome (nuovo, se non c'è), chiuderlo |
| `C-c p t`, `C-c p l` | [Ponteggio](https://avit-io.github.io/ponteggio/): il terminale del progetto, mandargli la riga |
| `C-c p g`, `C-c p s`, `C-c p n`, `C-c p e` | un garzone, andare a uno, il prossimo che ti aspetta, l'elenco di tutti |
| `C-c o` | Ocra chiara o scura |
| `C-x g`, `C-c u`, `C-x b` | magit, l'albero degli annullamenti, i buffer |

## Il repository

| | |
|---|---|
| `early-init.el`, `init.el` | l'avvio: che cosa si carica e in che ordine |
| `lisp/` | la configurazione (`base`, `look`, `search`, `code`, `ponteggio`, `keys`) e le librerie di casa (`daemon`, `clipboard`, `bench`) |
| `test/` | i test delle librerie di casa, l'avvio intero da solo, gli esempi del libro |
| `libro/` | il libricino, in Org (`make libro` ricalcola le risposte degli esempi) |
| `site/` | il sito: il libricino una pagina a capitolo, nei colori di Ocra (`make site`, `nix build .#site`) |
| `bin/intonaco-session` | un frame sull'Emacs che resta acceso |
| `nix/`, `flake.nix` | il pacchetto, l'overlay, il modulo per home-manager, i controlli |
| `tools/` | il logo, disegnato a puntini (`make logo`), come quelli di bottega e di Scalpello; gli esempi del libro, valutati; il sito, scritto dall'export HTML di Org |

## Costruirci sopra

Una configurazione che parte dall'intonaco carica il suo `early-init.el` e il suo `init.el`, poi i
propri moduli: aggiunge, e non cambia niente di ciò che c'è. Ha a disposizione:

- le altre lettere di `C-c`, per i propri tasti;
- `intonaco-look-segments`, le parole da aggiungere alla mode line;
- `intonaco-state-dir`, da scegliere prima di caricare l'`early-init.el`, per tenere uno stato proprio;
- nel pacchetto Nix, `passthru.packages` (la lista dei pacchetti di Emacs, da estendere) e
  `passthru.config` (la cartella da caricare per prima).

Scalpello è fatto così.

## Controllare

```
nix flake check         # i test, l'avvio da solo, il pacchetto
make test               # senza Nix: i soli test
```
