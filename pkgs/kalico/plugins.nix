{ lib
, stdenv
, python3
, fetchFromGitHub
, git
}:

let
  sp = python3.sitePackages;

  # Builder for plugins that are plain files/directories copied into the
  # firmware tree (e.g. Shake&Tune). Kalico only discovers modules under
  # klippy/extras/ and klippy/plugins/, so the plugin must land there.
  mkPlugin = {
    pname,
    version,
    src,
    description ? "",
    longDescription ? "",
    license ? lib.licenses.gpl3Only,
    maintainers ? [],
    propagatedBuildInputs ? [],
    installPath ? "klippy/extras",
    # Additional data files (e.g. bundled config databases) installed next
    # to the modules, where the plugin looks them up via __file__.
    extraFiles ? [],
    # Single-file module to install into installPath, relative to the source
    # root. Used by plugins that keep their module in a subdirectory (src/).
    sourceFile ? "",
  }:
  stdenv.mkDerivation {
    inherit pname version src description maintainers;

    # License as string for mkDerivation
    license = if builtins.isAttrs license then license.shortName else license;

    dontBuild = true;

    propagatedBuildInputs = propagatedBuildInputs;

    installPhase = ''
      runHook preInstall

      target=$out/${sp}/${installPath}
      mkdir -p "$target"

      if [ -n "${sourceFile}" ]; then
        install -Dm644 "${sourceFile}" "$target/$(basename "${sourceFile}")"
      # Handle shake_n_tune directory structure
      elif [ -d "shake_n_tune" ]; then
        cp -r shake_n_tune "$target"/
      # Handle single Python file
      elif [ -n "$(find . -maxdepth 1 -name '*.py' -print -quit)" ]; then
        find . -maxdepth 1 -name '*.py' -exec install -Dm644 {} "$target"/{} \;
      # Generic plugin package: only copy real Python packages (directories
      # with an __init__.py), so incidental top-level dirs (ci/, docs/, ...)
      # do not pollute the firmware module directories.
      else
        for dir in */; do
          [ -f "$dir/__init__.py" ] && cp -r "$dir" "$target"/
        done
      fi

      for file in ${lib.escapeShellArgs extraFiles}; do
        install -Dm644 "$file" "$target/$(basename "$file")"
      done

      runHook postInstall
    '';

    meta = {
      inherit description maintainers longDescription;
      license = "GPL-3.0";
      platforms = lib.platforms.linux;
    };
  };

  # Builder for plugins distributed as Python packages (wheels). Kalico
  # discovers plugins in klippy/plugins/, so such upstreams ship a
  # scaffolding module that re-exports load_config from the real package.
  mkPythonPlugin = {
    pname,
    version,
    src,
    description ? "",
    longDescription ? "",
    license ? lib.licenses.gpl3Only,
    maintainers ? [],
    propagatedBuildInputs ? [],
    nativeBuildInputs ? [],
    postInstall ? "",
  }:
  python3.pkgs.buildPythonPackage {
    inherit pname version src propagatedBuildInputs postInstall;

    format = "pyproject";

    nativeBuildInputs = nativeBuildInputs ++ (with python3.pkgs; [ setuptools git ]);

    # VCS-based versioning (hatch-vcs / setuptools-scm) cannot inspect a
    # plain source tree, and some build hooks shell out to git.
    env.SETUPTOOLS_SCM_PRETEND_VERSION = version;

    doCheck = false;

    meta = {
      inherit description maintainers longDescription;
      inherit license;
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

  cartographer = mkPythonPlugin {
    pname = "kalico-plugin-cartographer";
    version = "1.11.0";

    src = fetchFromGitHub {
      owner = "Cartographer3D";
      repo = "cartographer3d-plugin";
      rev = "v1.11.0";
      hash = "sha256-1XZDAPLjYGAtYaLTv/JBLZJH2rcGqObOAFwRuWX28es=";
    };

    nativeBuildInputs = with python3.pkgs; [
      hatchling
      hatch-vcs
    ];

    # scipy is optional upstream, but without it TEMPERATURE_CALIBRATE and
    # smooth (RBF-interpolated) bed meshes are unavailable.
    propagatedBuildInputs = with python3.pkgs; [
      typing-extensions
      numpy
      scipy
    ];

    # Upstream's scripts/install.sh writes this scaffolding into
    # klippy/plugins/ (or klippy/extras/ on plain Klipper).
    postInstall = ''
      mkdir -p $out/${sp}/klippy/plugins
      echo "from cartographer.extra import *" > $out/${sp}/klippy/plugins/cartographer.py
    '';

    description = "Cartographer3D eddy-current probe plugin for Klipper and Kalico";

    longDescription = ''
      The official Cartographer3D plugin: contactless scanning, contact probing,
      bed mesh calibration, temperature compensation and G-code macros.

      On Kalico with the central probe registry (v2026.10.00 and newer),
      Cartographer registers as `cartographer`. With `register_as_probe: true`
      (the default) it becomes the default probe; set it to `false` to register
      it as named-only. Select it explicitly with:

        PROBE PROBE=cartographer
        BED_MESH_CALIBRATE PROBE=cartographer METHOD=scan
    '';
  };

  autotune-tmc = mkPlugin {
    pname = "kalico-plugin-autotune-tmc";
    version = "unstable-2026-11-26";

    src = fetchFromGitHub {
      owner = "andrewmcgr";
      repo = "klipper_tmc_autotune";
      rev = "72cb8e01393c571de828aa7124d9abb881a72b35";
      hash = "sha256-iaqehwdRX/xnYY+kGxFlqgyOnKtdPEIzASz3ni142H4=";
    };

    # autotune_tmc.py loads this database relative to its own location.
    extraFiles = [ "motor_database.cfg" ];

    description = "Automatic TMC driver configuration and tuning for Klipper and Kalico";

    longDescription = ''
      Klipper TMC Autotune calculates good values for most registers of TMC
      stepper motor drivers from the motor's datasheet information and a
      selected tuning goal. It enables StealthChop by default on Z motors and
      extruders, uses CoolStep where possible, and switches to full-step
      operation at high speeds.

      Configure one section per stepper, referencing a motor from the bundled
      database:

        [autotune_tmc stepper_x]
        motor: ldo-42sth48-2004mah

      Values can be adjusted at runtime with the AUTOTUNE_TMC G-code command.
    '';

    license = lib.licenses.gpl3Only;
  };

  led-effect = mkPlugin {
    pname = "kalico-plugin-led-effect";
    version = "0.0.19";

    src = fetchFromGitHub {
      owner = "julianschill";
      repo = "klipper-led_effect";
      rev = "v0.0.19";
      hash = "sha256-ZGYk1Qdm7GFEiS7xepjqIlo1L/AZZKEEIOWdG9UA+4I=";
    };

    # Upstream keeps the module under src/ and links it into klippy/extras/
    # from its install script.
    sourceFile = "src/led_effect.py";

    description = "Addressable LED effects and animations for Klipper and Kalico";

    longDescription = ''
      LED Effects runs layered animations on addressable LEDs such as
      WS2812/Neopixel and APA102/Dotstar strips. Strips are defined with
      [neopixel] or [dotstar] sections, effects with [led_effect] sections,
      and controlled at runtime with SET_LED_EFFECT and STOP_LED_EFFECTS.

      Available layers include static, breathing, linear fade, blink, strobe,
      twinkle, gradient, pattern, comet, chase, cylon, fire and progress, as
      well as layers driven by heater temperature, analog pins, steppers,
      homing, switches and buttons. Multiple layers can be stacked and blended
      per effect, and the frame rate is configurable per effect.
    '';

    license = lib.licenses.gpl3Only;
  };

  # Future plugins can be added here:
  # example-plugin = mkPlugin { ... };
}
