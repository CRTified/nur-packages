{ lib
, python3
, fetchFromGitHub
, buildEnv
, makeBinaryWrapper
, stdenv
}:

let
  buildPythonApplication = python3.pkgs.buildPythonApplication;

  # Load plugins
  plugins = import ./plugins.nix {
    inherit lib stdenv python3 fetchFromGitHub;
  };

  finalPackage = buildPythonApplication (finalAttrs: {
    pname = "kalico";
    version = "unstable-2025-01-28";

    src = fetchFromGitHub {
      owner = "KalicoCrew";
      repo = "kalico";
      rev = "ae261624f57fb597dcffaa46062b1c58d3e5999d";
      hash = "sha256-IGbzXTnKTKVrvxyjNDeuWMgEMtIVIQsNekFXaQDICNk=";
    };

    postPatch = ''
      # Remove version pinning from pyproject.toml to use nixpkgs versions
      sed -i 's/"cffi==.*"/"cffi"/' pyproject.toml || true
      sed -i 's/"greenlet==.*"/"greenlet"/' pyproject.toml || true
      sed -i 's/"Jinja2>=.*"/"Jinja2"/' pyproject.toml || true
      sed -i 's/"markupsafe==.*"/"markupsafe"/' pyproject.toml || true
      sed -i 's/"numpy.*"/"numpy"/' pyproject.toml || true
      sed -i 's/"pyserial==.*"/"pyserial"/' pyproject.toml || true
      sed -i 's/"python-can~=.*"/"python-can"/' pyproject.toml || true
    '';

    # Core dependencies from pyproject.toml
    propagatedBuildInputs = with python3.pkgs; [
      cffi
      greenlet
      jinja2
      markupsafe
      numpy
      pyserial
      python-can
      setuptools
    ];

    format = "pyproject";

    # Disable version checks - Kalico pins specific versions but Nix provides different ones
    disabledCheckPhases = ["pythonRuntimeDepsCheckPhase"];
    
    doCheck = false;

    passthru = {
      withPlugins = f: (import ./wrapper.nix {
        inherit lib buildEnv makeBinaryWrapper python3;
        kalico = finalAttrs.finalPackage;
        inherit plugins;
      }) f;
      
      inherit plugins;
    };

    meta = with lib; {
      description = "Kalico: Klipper, but Limitless - Community-maintained fork of Klipper 3D printer firmware";
      longDescription = ''
        Kalico is a community-maintained fork of the Klipper firmware with support for
        experimental features and dangerous options. It includes a flexible plugin system
        for extending functionality with custom modules.
      '';
      homepage = "https://kalico.gg/";
      documentation = "https://docs.kalico.gg/";
      license = licenses.gpl3Only;
      maintainers = [ ];
      platforms = platforms.linux;
      mainProgram = "klipper";
    };
  });
in
finalPackage
