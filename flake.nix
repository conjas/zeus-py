{
  description = "Build zeus";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    zig = {
      url = "github:mitchellh/zig-overlay";
      inputs = {
        nixpkgs.follows = "nixpkgs";
      };
    };
    zls-overlay.url = "github:zigtools/zls/0.16.0";
  };

  outputs =
    {
      self,
      zig,
      zls-overlay,
      nixpkgs,
    }@inputs:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ zig.overlays.default ];
          };
          zigPkg = pkgs.zigpkgs."0.16.0";
          src = ./.;

          zigDeps = pkgs.stdenvNoCC.mkDerivation {
            name = "zeus-zig-deps";
            inherit src;
            nativeBuildInputs = [ zigPkg ];
            dontConfigure = true;
            buildPhase = ''
              rm -rf zig-pkg
              export ZIG_GLOBAL_CACHE_DIR=$TMPDIR/zig-cache
              export ZIG_LOCAL_CACHE_DIR=$TMPDIR/zig-local-cache
              mkdir -p "$ZIG_GLOBAL_CACHE_DIR/tmp"
              mkdir -p "$ZIG_LOCAL_CACHE_DIR"
              zig build --fetch=all
            '';
            installPhase = ''
              cp -r zig-pkg $out
            '';
            dontFixup = true;
            outputHashMode = "recursive";
            outputHashAlgo = "sha256";
            outputHash = "sha256-lvUbwPRHip6UW/6s6Oj6Ab36R/PdIIjsooFRxWPsFbU=";
          };
        in
        {
          default = pkgs.stdenv.mkDerivation {
            pname = "zeus";
            version = "0.1.0";
            inherit src;
            nativeBuildInputs = [ zigPkg ];
            buildInputs = with pkgs; [
              libX11
              libxcb
              libGLX
              libxi
              libxrandr
              libGL
              libxcursor
              libxext
              libxfixes
              libxinerama
              libxkbcommon
            ];
            dontConfigure = true;

            buildPhase = ''
              rm -rf zig-pkg
              ln -s ${zigDeps} zig-pkg
              export ZIG_GLOBAL_CACHE_DIR=$TMPDIR/zig-cache
              export ZIG_LOCAL_CACHE_DIR=$TMPDIR/zig-local-cache
              zig build -Doptimize=ReleaseSafe -Dtarget=x86_64-linux-gnu \
                --search-prefix ${pkgs.libGL.dev} \
                --search-prefix ${pkgs.libX11.dev} \
                --search-prefix ${pkgs.libXrandr.dev} \
                --search-prefix ${pkgs.libXinerama.dev} \
                --search-prefix ${pkgs.libXi.dev} \
                --search-prefix ${pkgs.libXcursor.dev} \
                --search-prefix ${pkgs.libXext.dev} \
                --search-prefix ${pkgs.libXfixes.dev} \
                --search-prefix ${pkgs.libxcb.dev} \
                --search-prefix ${pkgs.libxkbcommon.dev} \
                --search-prefix ${pkgs.libGL} \
                --search-prefix ${pkgs.libX11} \
                --search-prefix ${pkgs.libXrandr} \
                --search-prefix ${pkgs.libXinerama} \
                --search-prefix ${pkgs.libXi} \
                --search-prefix ${pkgs.libXcursor} \
                --search-prefix ${pkgs.libXext} \
                --search-prefix ${pkgs.libXfixes} \
                --search-prefix ${pkgs.libxcb} \
                --search-prefix ${pkgs.libxkbcommon} \
                --search-prefix ${pkgs.lib.getDev pkgs.xorgproto} \
                --search-prefix ${pkgs.lib.getDev pkgs.libxrender}
            '';

            installPhase = ''
              mkdir -p $out/bin
              cp zig-out/bin/zeus $out/bin/
            '';
            postFixup = ''
              ${pkgs.patchelf}/bin/patchelf --add-rpath "${
                pkgs.lib.makeLibraryPath [
                  pkgs.libGL
                  pkgs.libX11
                  pkgs.libXrandr
                  pkgs.libXinerama
                  pkgs.libXi
                  pkgs.libXcursor
                  pkgs.libXext
                  pkgs.libXfixes
                  pkgs.libxcb
                  pkgs.libxkbcommon
                ]
              }"  "$out/bin/zeus"
              ${pkgs.patchelf}/bin/patchelf  --set-interpreter "$(cat "$NIX_CC/nix-support/dynamic-linker")"  "$out/bin/zeus"
            '';
          };
        }
      );

      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ zig.overlays.default ];
          };
          zls = inputs.zls-overlay.packages.${system}.zls.overrideAttrs (old: {
            nativeBuildInputs = [ pkgs.zigpkgs."0.16.0" ];
          });
        in
        {
          default = pkgs.mkShell {

            nativeBuildInputs = [
              pkgs.zigpkgs."0.16.0"
              zls
            ];

            buildInputs = with pkgs; [
              libGL
              libX11
              libxcb
              libxext
              libxfixes
              libxrender
              libxcursor
              libxrandr
              libxi
              libxinerama
              libxkbcommon
              wayland
            ];
            shellHook = ''
              zig version
            '';
          };
        }
      );
    };

}
