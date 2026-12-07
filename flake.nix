{
  description = "Intonaco: Emacs as one wants it, the look and the standard tools, ready for Nix";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
  # From bottega only Ocra: the palette (lisp/bottega-ocra.eld) and what writes the colours for tmux
  # (lisp/bottega-ocra.el). As source, without evaluating its flake.
  inputs.bottega = { url = "github:avit-io/bottega"; flake = false; };

  outputs = { self, nixpkgs, bottega }:
    let
      # ponytail: x86_64-linux only, like bottega and Scalpello; genAttrs over systems when needed.
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; overlays = [ self.overlays.default ]; };
    in
    {
      # For those who want Intonaco in their own nixpkgs: NixOS, home-manager, Scalpello.
      overlays.default = final: prev: {
        intonaco-ocra = "${bottega}/lisp";
        intonaco-sessionizer = final.callPackage ./nix/sessionizer.nix { };
        intonaco = final.callPackage ./nix/intonaco.nix { emacs = final.emacs-nox; ocra = final.intonaco-ocra; };
        intonaco-gui = final.callPackage ./nix/intonaco.nix { emacs = final.emacs; ocra = final.intonaco-ocra; };
      };

      packages.${system} = {
        default = pkgs.intonaco;
        inherit (pkgs) intonaco intonaco-gui intonaco-sessionizer;
      };

      # nix run github:avit-io/intonaco              → Emacs in the terminal
      # nix run github:avit-io/intonaco#sessionizer  → pick a project
      apps.${system} = {
        default = { type = "app"; program = "${pkgs.intonaco}/bin/intonaco"; };
        sessionizer = { type = "app"; program = "${pkgs.intonaco}/bin/intonaco-sessionizer"; };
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
        # The Go tests run in the checkPhase of buildGoModule.
        sessionizer = pkgs.intonaco-sessionizer;

        # The house libraries, the whole configuration started alone, and the book's examples
        # evaluated again, with the Emacs that has its packages.
        lisp = pkgs.runCommand "intonaco-test-lisp"
          {
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [ ./early-init.el ./init.el ./lisp ./test ./libro ./tools/libro.el ./tools/good-parts.el ];
            };
          } ''
          export HOME=$TMPDIR
          cp -r $src/. . && chmod -R u+w .
          ${pkgs.intonaco.emacsWithPackages}/bin/emacs --batch -Q -L lisp -L ${pkgs.intonaco-ocra} \
            --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile \
            lisp/intonaco-ocra.el lisp/intonaco-tmux.el lisp/intonaco-bench.el
          ${pkgs.intonaco.emacsWithPackages}/bin/emacs --batch -Q -L lisp -L ${pkgs.intonaco-ocra} \
            -l test/intonaco-test.el -f ert-run-tests-batch-and-exit
          touch $out
        '';

        package = pkgs.intonaco;
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = [ pkgs.intonaco pkgs.go pkgs.gopls pkgs.tmux pkgs.fzf pkgs.ripgrep pkgs.gnumake ];
        OCRA = "${pkgs.intonaco-ocra}";
      };

      formatter.${system} = pkgs.nixpkgs-fmt;
    };
}
