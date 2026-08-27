{ lib
, stdenv
, python3
, fetchFromGitHub
}:

let
  mkPlugin = {
    pname,
    version,
    src,
    description ? "",
    longDescription ? "",
    license ? lib.licenses.gpl3Only,
    maintainers ? [],
    propagatedBuildInputs ? [],
  }:
  stdenv.mkDerivation {
    inherit pname version src description maintainers;
    
    # License as string for mkDerivation
    license = if builtins.isAttrs license then license.shortName else license;

    dontBuild = true;

    propagatedBuildInputs = propagatedBuildInputs;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/lib/python${lib.versions.majorMinor python3.version}/site-packages

      # Copy plugin to site-packages
      # Handle shake_n_tune directory structure
      if [ -d "shake_n_tune" ]; then
        cp -r shake_n_tune $out/lib/python${lib.versions.majorMinor python3.version}/site-packages/
      # Handle single Python file
      elif [ -f "*.py" ]; then
        find . -maxdepth 1 -name "*.py" -exec install -Dm644 {} $out/lib/python${lib.versions.majorMinor python3.version}/site-packages/{} \;
      # Generic plugin package
      else
        find . -maxdepth 1 -type d ! -name '.' -exec cp -r {} $out/lib/python${lib.versions.majorMinor python3.version}/site-packages/ \;
      fi

      runHook postInstall
    '';

    meta = {
      inherit description maintainers longDescription;
      license = "GPL-3.0";
      platforms = lib.platforms.linux;
    };
  };

in
{
  shake-tune = mkPlugin {
    pname = "kalico-plugin-shake-tune";
    version = "6.0.0";

    src = fetchFromGitHub {
      owner = "Frix-x";
      repo = "klippain-shaketune";
      rev = "354ee4be6db218715239f7b9411c2c37fdea23dd";
      hash = "sha256-ztgLp8PUJafUBt/PdlGj5x7ER5vxw4uIfh3/3Cbl8Ps=";
    };

    description = "Klipper Shake&Tune: Input shaper calibration and visualization for 3D printers";

    longDescription = ''
      Shake&Tune is a Klipper plugin from the Klippain ecosystem that creates insightful
      visualizations to help troubleshoot mechanical problems and calibrate input shaper
      filters. It works with any Klipper machine equipped with an accelerometer.

      Features:
      - Real-time accelerometer data collection
      - Frequency response analysis and visualization
      - Input shaper filter calibration
      - Vibration profile generation
      - Macro integration for web UI
    '';

    license = lib.licenses.gpl3Only;

    # Additional Python dependencies that shake-tune requires
    propagatedBuildInputs = with python3.pkgs; [
      matplotlib
      gitpython
      zstandard
    ];
  };

  # Future plugins can be added here:
  # example-plugin = mkPlugin { ... };
}
