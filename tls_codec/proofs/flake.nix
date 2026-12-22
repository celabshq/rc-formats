# Development shell for the `tls_codec` proofs: `nix develop ./tls_codec/proofs`
#
# Provides
# - cargo-hax 0.5.0 (the release `hax-lib = "0.5.0"` and `../hax.toml` are
#   written for);
# - the Rust toolchain charon's driver links against (the `rust-toolchain`
#   of the charon release pinned in `../hax.toml`), so that charon runs
#   without rustup (`CHARON_TOOLCHAIN_IS_IN_PATH`);
# - Lean v4.35.0 (`tls-codec/lean/lean-toolchain`), without elan.
#
# charon and aeneas themselves are not provided here: cargo-hax installs the
# versions pinned in `../hax.toml` into its tool cache (`~/.cache/hax/tools`)
# on first use (`cargo hax tools install`, or implicitly on extraction).
{
  description = "Toolchain for the tls_codec proofs (cargo-hax 0.5.0, Lean 4.35.0)";

  inputs = {
    hax.url = "github:cryspen/hax/cargo-hax-v0.5.0";
    nixpkgs.follows = "hax/nixpkgs";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      hax,
      rust-overlay,
    }:
    let
      # The platforms both the Lean release and charon/aeneas releases cover.
      systems = {
        x86_64-linux = {
          asset = "lean-4.35.0-linux.tar.zst";
          hash = "sha256-colZekRUMkbJInuMrlAXZ+CVzhf21Ei5X8So3Jcmj20=";
        };
        aarch64-linux = {
          asset = "lean-4.35.0-linux_aarch64.tar.zst";
          hash = "sha256-yPD4o5IOg5cYsTQ+Z4H9gKPpsQJPvNcHjrMPVOgGsCg=";
        };
      };
      forAllSystems = f: nixpkgs.lib.mapAttrs f systems;
    in
    {
      packages = forAllSystems (
        system: leanRelease:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ rust-overlay.overlays.default ];
          };
        in
        {
          # The official release build, as elan would install it for
          # `leanprover/lean4:v4.35.0`, so that mathlib's cache matches.
          lean = pkgs.stdenv.mkDerivation {
            pname = "lean4";
            version = "4.35.0";
            src = pkgs.fetchurl {
              url = "https://github.com/leanprover/lean4/releases/download/v4.35.0/${leanRelease.asset}";
              inherit (leanRelease) hash;
            };
            nativeBuildInputs = [
              pkgs.zstd
              pkgs.autoPatchelfHook
            ];
            buildInputs = [
              pkgs.stdenv.cc.cc.lib
              pkgs.zlib
            ];
            unpackPhase = ''
              tar --zstd -xf $src
            '';
            installPhase = ''
              mkdir -p $out
              cp -r lean-*/* $out/
            '';
            dontStrip = true;
          };

          # `channel` and `components` of the `rust-toolchain` file shipped with
          # charon nightly-2026.10.31 (the version `../hax.toml` pins).
          charon-toolchain = pkgs.rust-bin.nightly."2026-09-17".default.override {
            extensions = [
              "rustc-dev"
              "llvm-tools"
              "rust-src"
              "miri"
            ];
          };

          cargo-hax = hax.packages.${system}.hax;
        }
      );

      devShells = forAllSystems (
        system: _:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          p = self.packages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = [
              p.cargo-hax
              p.charon-toolchain
              p.lean
              pkgs.curl
              pkgs.git
              pkgs.python3
            ];
            # charon: use the toolchain in PATH instead of rustup.
            CHARON_TOOLCHAIN_IS_IN_PATH = "1";
            shellHook = ''
              # cargo looks up subcommands in `$CARGO_HOME/bin` before `PATH`,
              # so a `cargo-hax` in `~/.cargo/bin` would shadow this one in
              # `cargo hax`. A separate `CARGO_HOME` (registry cache included)
              # keeps it out.
              export CARGO_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}/tls-codec-proofs/cargo"
              mkdir -p "$CARGO_HOME"
              # The charon-driver binary cargo-hax downloads links against
              # `librustc_driver` of exactly this toolchain.
              export LD_LIBRARY_PATH=${p.charon-toolchain}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
            '';
          };
        }
      );
    };
}
