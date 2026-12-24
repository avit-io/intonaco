# Emacs with the packages already inside and Intonaco's configuration.
#
# The package exposes:
#   bin/intonaco              → the configured Emacs (alias of bin/emacs)
#   bin/emacs                 → the same, so `emacsclient -a ''` starts this one
#   bin/emacsclient           → finds the bin/emacs above
#   bin/intonaco-session      → a frame on the daemon of this Emacs, started if it is not there
#   share/intonaco/           → early-init.el, init.el, lisp/
#
# The configuration is in the Nix store (read-only): the state goes to
# $XDG_STATE_HOME/intonaco, as set in early-init.el.
#
# A configuration built on Intonaco (Scalpello) takes `packages' and `config' from passthru:
# the same list of Emacs packages, and the directory to load first.
{ lib
, stdenvNoCC
, makeWrapper
, emacs
, racket
, ripgrep
, direnv
, yaml-language-server
, claude-agent-acp
}:

let
  # The packages, as a function of Emacs's package set: so that what is built on Intonaco can
  # add its own to the same list.
  packages = epkgs: with epkgs; [
    # search
    vertico
    orderless
    marginalia
    consult
    corfu
    cape
    minuet
    # code
    envrc
    racket-mode
    magit
    vundo
    treesit-auto
    haskell-mode
    haskell-ts-mode
    nix-mode
    nix-ts-mode
    gleam-ts-mode
    terraform-mode
    treesit-grammars.with-all-grammars
    # keys
    which-key
    # writing Emacs Lisp
    sinopia
    # agents and terminals in buffers
    ponteggio
    eat
    # the look: the Ocra themes (avit-io/ocra)
    ocra
  ];
  emacsWithPackages = emacs.pkgs.withPackages packages;

  config = stdenvNoCC.mkDerivation {
    pname = "intonaco-config";
    version = "0.1.0";
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [ ../early-init.el ../init.el ../lisp ];
    };
    installPhase = ''
      mkdir -p $out
      cp -r early-init.el init.el lisp $out/
    '';
  };
in
stdenvNoCC.mkDerivation {
  pname = "intonaco";
  version = "0.1.0";

  dontUnpack = true;
  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/share
    ln -s ${config} $out/share/intonaco

    # Racket is on the PATH for racket-mode, which needs `racket' for the prompt and the checking.
    # The YAML server too: YAML belongs to no project. And claude-agent-acp, through which a
    # session of Ponteggio speaks to Claude Code. As a suffix, so that a project's own wins.
    # COLORTERM: Emacs reads it when it starts, and without it shows a theme in few colours,
    # whatever the terminal can do.
    makeWrapper ${emacsWithPackages}/bin/emacs $out/bin/emacs \
      --set-default COLORTERM truecolor \
      --add-flags "--init-directory=${config}" \
      --suffix PATH : "${lib.makeBinPath [ racket ripgrep direnv yaml-language-server claude-agent-acp ]}" \
      --prefix PATH : "$out/bin"
    ln -s emacs $out/bin/intonaco

    makeWrapper ${emacsWithPackages}/bin/emacsclient $out/bin/emacsclient \
      --prefix PATH : "$out/bin"

    makeWrapper ${../bin/intonaco-session} $out/bin/intonaco-session \
      --prefix PATH : "$out/bin"
    runHook postInstall
  '';

  passthru = { inherit packages emacsWithPackages config; };

  meta = {
    description = "Emacs as one wants it: the look, and the standard tools";
    homepage = "https://github.com/avit-io/intonaco";
    mainProgram = "intonaco";
    platforms = lib.platforms.unix;
  };
}
