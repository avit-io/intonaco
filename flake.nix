{
  description = "Intonaco: Emacs as one wants it, the look and the standard tools, ready for Nix";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  # Ocra, the visual language of avit-io: its Emacs themes (ocra-theme, ocra-lisp), and the
  # colours of the site.
  inputs.ocra = { url = "github:avit-io/ocra"; inputs.nixpkgs.follows = "nixpkgs"; };

  # Sinopia: Emacs Lisp by its ways in and out, with laws as tests. A package of this Emacs.
  inputs.sinopia = { url = "github:avit-io/sinopia"; inputs.nixpkgs.follows = "nixpkgs"; };

  # Ponteggio: agents and terminals in buffers of Emacs, and a line that says which one waits for
  # you. A package of this Emacs; its Sinopia is this one.
  inputs.ponteggio = {
    url = "github:avit-io/ponteggio";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.sinopia.follows = "sinopia";
    inputs.ocra.follows = "ocra";
  };

  outputs = { self, nixpkgs, ocra, sinopia, ponteggio }:
    let
      # ponytail: x86_64-linux only, like Scalpello; genAttrs over systems when needed.
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ self.overlays.default ];
        # claude-agent-acp is unfree, and so is the Claude Code it runs: only these two.
        config.allowUnfreePredicate = pkg:
          builtins.elem (nixpkgs.lib.getName pkg) [ "claude-agent-acp" "claude-code" ];
      };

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
        make site OCRA=${ocra}/lisp
        cp -r _build/intonaco $out
      '';
    in
    {
      # For those who want Intonaco in their own nixpkgs: NixOS, home-manager, Scalpello.
      # The overlays of Sinopia, Ocra and Ponteggio come with it: who takes this one has
      # `sinopia', `ocra' and `ponteggio' among the Emacs packages.
      overlays.default = nixpkgs.lib.composeManyExtensions [
        sinopia.overlays.default
        ocra.overlays.default
        ponteggio.overlays.default
        (final: prev: {
          intonaco = final.callPackage ./nix/intonaco.nix { emacs = final.emacs-nox; };
          intonaco-gui = final.callPackage ./nix/intonaco.nix { emacs = final.emacs; };
        })
      ];

      packages.${system} = {
        default = pkgs.intonaco;
        inherit (pkgs) intonaco intonaco-gui;
        # nix build .#site → the book as a site (https://avit-io.github.io/intonaco/)
        inherit site;
      };

      # nix run github:avit-io/intonaco          → Emacs in the terminal
      # nix run github:avit-io/intonaco#session  → a frame on the daemon, started if it is not there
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
            daemon = lib.mkOption { type = lib.types.bool; default = false; description = "Emacs as a service of the user, that intonaco-session opens on."; };
          };
          config = lib.mkIf cfg.enable (
            let package = if cfg.gui then pkgs.intonaco-gui else pkgs.intonaco; in {
              nixpkgs.overlays = [ self.overlays.default ];
              home.packages = [ package ];
              services.emacs = lib.mkIf cfg.daemon { enable = true; inherit package; };
              # Emacs asks its own environment, not the terminal's: without it, 256 colours.
              systemd.user.services.emacs = lib.mkIf cfg.daemon { Service.Environment = "COLORTERM=truecolor"; };
            });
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
          ${pkgs.intonaco.emacsWithPackages}/bin/emacs --batch -Q -L lisp \
            --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile \
            lisp/intonaco-daemon.el lisp/intonaco-clipboard.el lisp/intonaco-bench.el
          ${pkgs.intonaco.emacsWithPackages}/bin/emacs --batch -Q -L lisp \
            -l test/intonaco-test.el -f ert-run-tests-batch-and-exit
          touch $out
        '';

        package = pkgs.intonaco;
        inherit site;
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = [ pkgs.intonaco pkgs.ripgrep pkgs.gnumake ];
        OCRA = "${ocra}/lisp";
      };

      formatter.${system} = pkgs.nixpkgs-fmt;
    };
}
