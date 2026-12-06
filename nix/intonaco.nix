# Emacs with the packages already inside and Intonaco's configuration.
#
# The package exposes:
#   bin/intonaco              → the configured Emacs (alias of bin/emacs)
#   bin/emacs                 → the same, so `emacsclient -a ''` starts this one
#   bin/emacsclient           → finds the bin/emacs above
#   bin/intonaco-sessionizer  → with fzf and this emacsclient on the PATH
#   share/intonaco/           → early-init.el, init.el, lisp/, tmux/, ocra/
#   share/intonaco/tmux/ocra.conf → the colours of Ocra for tmux, from bottega (bottega-ocra.el)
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
, fzf
, direnv
, intonaco-sessionizer
, ocra # bottega's lisp/: the palette (bottega-ocra.eld) and what writes the colours for tmux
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
    # code
    envrc
    racket-mode
    magit
    vundo
    treesit-auto
    haskell-mode
    nix-mode
    gleam-ts-mode
    treesit-grammars.with-all-grammars
    # keys
    which-key
  ];
  emacsWithPackages = emacs.pkgs.withPackages packages;

  config = stdenvNoCC.mkDerivation {
    pname = "intonaco-config";
    version = "0.1.0";
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [ ../early-init.el ../init.el ../lisp ../tmux ];
    };
    nativeBuildInputs = [ emacs ];
    installPhase = ''
      mkdir -p $out/ocra
      cp -r early-init.el init.el lisp tmux $out/
      cp ${ocra}/bottega-ocra.eld $out/ocra/
      export HOME=$TMPDIR
      emacs --batch -Q -L ${ocra} -l bottega-ocra -f bottega-ocra-batch tmux > $out/tmux/ocra.conf
      emacs --batch -Q -L ${ocra} -l bottega-ocra -f bottega-ocra-batch tmux-light > $out/tmux/ocra-light.conf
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
    makeWrapper ${emacsWithPackages}/bin/emacs $out/bin/emacs \
      --add-flags "--init-directory=${config}" \
      --suffix PATH : "${lib.makeBinPath [ racket ripgrep direnv ]}" \
      --prefix PATH : "$out/bin"
    ln -s emacs $out/bin/intonaco

    makeWrapper ${emacsWithPackages}/bin/emacsclient $out/bin/emacsclient \
      --prefix PATH : "$out/bin"

    makeWrapper ${lib.getExe intonaco-sessionizer} $out/bin/intonaco-sessionizer \
      --prefix PATH : "$out/bin:${lib.makeBinPath [ fzf ]}"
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
