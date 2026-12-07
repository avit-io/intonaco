<p align="center"><img src="logo.svg" width="200" alt="Intonaco: un pezzo di muro su un pavimento a scacchi, a sinistra i mattoni nudi, a destra l'intonaco fresco fino al bordo della giornata, e una cazzuola posata a terra, a puntini"></p>

# Intonaco

Emacs come lo si vuole: com'è fatto a vedersi, e come si usa con gli strumenti di tutti. È fatto per
chi arriva da Neovim e dal modo di lavorare di Primeagen: un progetto per sessione di tmux, una
ricerca che non fa aspettare, uno schermo senza ornamenti, i colori di Ocra. Non rifà Neovim dentro
Emacs: ne prende le idee e le realizza in Lisp.

L'intonaco è lo strato di calce su cui si dipinge l'affresco: si stende fresco, una giornata alla
volta, sopra i mattoni. [Scalpello](https://github.com/avit-io/scalpello)
parte da qui e ci aggiunge il suo motore, scritto in [bottega](https://github.com/avit-io/bottega):
chi vuole solo l'Emacs prende l'intonaco.

## Il libricino

Chi apre Emacs per la prima volta trova in [`libro/`](libro/README.org) *Sotto l'intonaco*: dieci
capitoli brevi, in Org, sul modello di Emacs (il ciclo dei comandi, i buffer e le finestre, le
tabelle dei tasti, i modi, le domande che Emacs sa rispondere su sé stesso) e un programma per il
primo mese. Non è un elenco di tasti: è ciò da cui i tasti si ricavano. Si legge dentro Emacs, dove
ogni esempio si valuta con `C-c C-c`; le risposte scritte sotto gli esempi le ha calcolate un Emacs
con Intonaco caricato, e un test controlla che siano ancora quelle.

## Installarlo con Nix

Serve [Nix](https://nixos.org) con i flake.

```
nix run github:avit-io/intonaco              # Emacs, già pronto, nel terminale
nix run github:avit-io/intonaco#sessionizer  # scegli un progetto e aprine la sessione
nix profile install github:avit-io/intonaco  # per tenerlo
```

Con home-manager, sulla macchina di lavoro:

```nix
{
  inputs.intonaco.url = "github:avit-io/intonaco";
  # …
  home-manager.users.me = {
    imports = [ intonaco.homeManagerModules.default ];
    programs.intonaco.enable = true;   # gui = true per l'Emacs con le finestre
  };
}
```

Su NixOS, o in un nixpkgs proprio, c'è l'overlay: `intonaco.overlays.default` dà `pkgs.intonaco`
(il terminale) e `pkgs.intonaco-gui`. Il pacchetto porta con sé il frammento per tmux:

```
source-file ~/.nix-profile/share/intonaco/tmux/intonaco.conf
source-file ~/.nix-profile/share/intonaco/tmux/ocra.conf
```

Tutto ciò da cui dipende è fissato in `flake.lock`: nixpkgs (Emacs e i suoi pacchetti, Go, Racket per
racket-mode) e, di bottega, solo Ocra, la tavolozza dei colori. La configurazione sta nello store, in
sola lettura; lo stato (la cronologia, le copie, le cache) va in `$XDG_STATE_HOME/intonaco`.

Senza Nix si clona il repository in `~/.config/emacs`: i pacchetti arrivano da ELPA e MELPA al primo
avvio, nell'ultima versione e non fissati; la tavolozza di Ocra si trova in un clone di bottega
accanto, `../bottega`. Il sessionizer si compila con `go install ./cmd/intonaco-sessionizer`.

## I tasti

I tasti di Emacs restano tutti. Si aggiunge una mappa su `C-z`, che dopo mezzo secondo di esitazione
mostra da sé che cosa contiene.

| | |
|---|---|
| `prefix f`, `C-z f` | il sessionizer: un progetto, una sessione, un daemon di Emacs |
| `C-z p f`, `C-z p s`, `C-z p v` | trovare un file, cercare nel progetto, la cartella |
| `C-z l a`, `C-z l r`, `C-z l f` | il linguaggio: azioni, rinominare, formattare (eglot) |
| `C-z r`, `C-z q` | le ricette del progetto, il quaderno |
| `C-z t`, `C-z s` | una finestra di tmux, mandarle la riga |
| `C-z o` | Ocra chiara o scura |
| `C-z g`, `C-z u`, `C-z b` | magit, l'albero degli annullamenti, i buffer |

## Il repository

| | |
|---|---|
| `early-init.el`, `init.el` | l'avvio: che cosa si carica e in che ordine |
| `lisp/` | la configurazione (`base`, `look`, `search`, `code`, `keys`) e le librerie di casa (`ocra`, `tmux`, `bench`) |
| `test/` | i test delle librerie di casa, l'avvio intero da solo, gli esempi del libro |
| `libro/` | il libricino, in Org (`make libro` ricalcola le risposte degli esempi) |
| `cmd/intonaco-sessionizer/` | il sessionizer, in Go |
| `tmux/` | il frammento di configurazione per tmux |
| `nix/`, `flake.nix` | il pacchetto, l'overlay, il modulo per home-manager, i controlli |
| `tools/` | il logo, disegnato a puntini (`make logo`), come quelli di bottega e di Scalpello; gli esempi del libro, valutati |

## Costruirci sopra

Una configurazione che parte dall'intonaco carica il suo `early-init.el` e il suo `init.el`, poi i
propri moduli: aggiunge, e non cambia niente di ciò che c'è. Ha a disposizione:

- `intonaco-leader-map`, la mappa su `C-z`, a cui aggiungere i propri tasti;
- `intonaco-look-segments`, le parole da aggiungere alla mode line;
- `intonaco-state-dir`, da scegliere prima di caricare l'`early-init.el`, per tenere uno stato proprio;
- nel pacchetto Nix, `passthru.packages` (la lista dei pacchetti di Emacs, da estendere) e
  `passthru.config` (la cartella da caricare per prima).

Scalpello è fatto così.

## Controllare

```
nix flake check         # i test di Lisp e di Go, l'avvio da solo, il pacchetto
make test               # senza Nix: i soli test
```
