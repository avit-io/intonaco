{
  description = "Intonaco: Emacs as one wants it, the look and the standard tools, ready for Nix";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  # From bottega only Ocra: the palette (lisp/bottega-ocra.eld). As source, without evaluating its flake.
  inputs.bottega = { url = "github:avit-io/bottega"; flake = false; };

  # Sinopia: Emacs Lisp by its ways in and out, with laws as tests. A package of this Emacs.
  inputs.sinopia = { url = "github:avit-io/sinopia"; inputs.nixpkgs.follows = "nixpkgs"; };

  outputs = { self, nixpkgs, bottega, sinopia }:
    let
      # ponytail: x86_64-linux only, like bottega and Scalpello; genAttrs over systems when needed.
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; overlays = [ self.overlays.default ]; };

      # The site: the book (libro/), a page a chapter, with Org's own HTML export, in the colours
      # of Ocra (make site). It needs only Emacs: nothing is evaluated, the answers are in the files.
      site = pkgs.runCommand "intonaco-site"
        {
          nativeBuildInputs = [ pkgs.emacs-nox pkgs.gnumake ];
          src = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [ ./libro ./site ./tools/sito.el ./logo.svg ./Makefile ];
          };
        } ''
        export HOME=$TMPDIR
        cp -r $src src && chmod -R u+w src && cd src
        make site OCRA=${pkgs.intonaco-ocra}
        cp -r _build/intonaco $out
      '';
    in
    {
      # For those who want Intonaco in their own nixpkgs: NixOS, home-manager, Scalpello.
      # Sinopia's overlay comes with it: who takes this one has `sinopia' among the Emacs packages.
      overlays.default = nixpkgs.lib.composeExtensions sinopia.overlays.default (final: prev: {
        intonaco-ocra = "${bottega}/lisp";
        intonaco = final.callPackage ./nix/intonaco.nix { emacs = final.emacs-nox; ocra = final.intonaco-ocra; };
        intonaco-gui = final.callPackage ./nix/intonaco.nix { emacs = final.emacs; ocra = final.intonaco-ocra; };
      });

      packages.${system} = {
        default = pkgs.intonaco;
        inherit (pkgs) intonaco intonaco-gui;
        # nix build .#site → the book as a site (https://avit-io.github.io/intonaco/)
        inherit site;
      };

      # nix run github:avit-io/intonaco          → Emacs in the terminal
      # nix run github:avit-io/intonaco#session  → Emacs for this tmux session
      apps.${system} = {
        default = { type = "app"; program = "${pkgs.intonaco}/bin/intonaco"; };
        session = { type = "app"; program = "${pkgs.intonaco}/bin/intonaco-session"; };
      };

      # home-manager: imports = [ intonaco.homeManagerModules.default ]; programs.intonaco.enable = true;
      homeManagerModules.default = { config, lib, pkgs, ... }:
        let cfg = config.programs.intonaco; in {
          options.programs.intonaco = {
            enable = lib.mkEnableOption "Intonaco, Emacs as one wants it";
            gui = lib.mkOption { type = lib.types.bool; default = false; description = "Emacs with its windows, not only the terminal."; };
          };
          config = lib.mkIf cfg.enable {
            nixpkgs.overlays = [ self.overlays.default ];
            home.packages = [ (if cfg.gui then pkgs.intonaco-gui else pkgs.intonaco) ];
          };
        };

      checks.${system} = {
        # The house libraries, the whole configuration started alone, and the book's examples
        # evaluated again, with the Emacs that has its packages.
        lisp = pkgs.runCommand "intonaco-test-lisp"
          {
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [ ./early-init.el ./init.el ./lisp ./test ./libro ./tools/libro.el ./tools/good-parts.el ./tools/sito.el ];
            };
          } ''
          export HOME=$TMPDIR
          cp -r $src/. . && chmod -R u+w .
          ${pkgs.intonaco.emacsWithPackages}/bin/emacs --batch -Q -L lisp -L ${pkgs.intonaco-ocra} \
            --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile \
            lisp/intonaco-ocra.el lisp/intonaco-tmux.el lisp/intonaco-clipboard.el lisp/intonaco-bench.el
          ${pkgs.intonaco.emacsWithPackages}/bin/emacs --batch -Q -L lisp -L ${pkgs.intonaco-ocra} \
            -l test/intonaco-test.el -f ert-run-tests-batch-and-exit
          touch $out
        '';

        package = pkgs.intonaco;
        inherit site;
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = [ pkgs.intonaco pkgs.tmux pkgs.ripgrep pkgs.gnumake ];
        OCRA = "${pkgs.intonaco-ocra}";
      };

      formatter.${system} = pkgs.nixpkgs-fmt;
    };
}
