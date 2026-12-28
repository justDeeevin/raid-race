{
  self,
  nixpkgs,
  crane,
  ...
}:
let
  eachSystem =
    systems: f:
    let
      op =
        attrs: system:
        let
          ret = f system;
          op =
            attrs: key:
            attrs
            // {
              ${key} = (attrs.${key} or { }) // {
                ${system} = ret.${key};
              };
            };
        in
        builtins.foldl' op attrs (builtins.attrNames ret);
    in
    builtins.foldl' op { } systems;

  eachDefaultSystem = eachSystem [
    "aarch64-linux"
    "aarch64-darwin"
    "x86_64-linux"
  ];
in
eachDefaultSystem (
  system:
  let
    pkgs = nixpkgs.legacyPackages.${system};
    inherit (pkgs) lib;

    craneLib = crane.mkLib pkgs;
    src = craneLib.cleanCargoSource ./.;

    dyLibs = with pkgs; [
      wayland.dev
      alsa-lib.dev
      libudev-zero
    ];

    commonArgs = {
      inherit src;
      strictDeps = true;
      nativeBuildInputs = with pkgs; [
        pkg-config
        mold
      ];
      buildInputs = dyLibs;
    };
    cargoArtifacts = craneLib.buildDepsOnly commonArgs;

    individualCrateArgs = commonArgs // {
      inherit cargoArtifacts;
      inherit (craneLib.crateNameFromCargoToml { inherit src; }) version;
      doCheck = false;
    };

    fileSetForCrate =
      crate:
      lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions (
          [
            ./Cargo.toml
            ./Cargo.lock
          ]
          ++ (map craneLib.fileset.commonCargoSources [
            ./crates/hakari
            # TODO: lib
            crate
          ])
        );
      };

    raid-race = craneLib.buildPackage (
      individualCrateArgs
      // {
        pname = "raid-race";
        cargoExtraArgs = "-p raid-race";
        src = fileSetForCrate ./crates/game;
      }
    );
    # TODO: auth
  in
  {
    checks = {
      inherit raid-race;

      clippy = craneLib.cargoClippy (
        commonArgs
        // {
          inherit cargoArtifacts;
          cargoClippyExtraArgs = "--all-targets -- --deny warnings";
        }
      );

      hakari = craneLib.mkCargoDerivation {
        inherit src;
        pname = "raid-race-hakari";
        cargoArtifacts = null;
        doInstallCargoArtifacts = false;

        buildPhaseCargoCommand =
          # sh
          ''
            cargo hakari generate --diff
            cargo hakari manage-deps
            cargo hakari verify
          '';

        nativeBuildInputs = [ pkgs.cargo-hakari ];
      };
    };

    packages = {
      inherit raid-race;
    };

    devShells.default = craneLib.devShell {
      checks = self.checks.${system};
      LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath dyLibs;
    };
  }
)
