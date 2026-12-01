{ lib
, stdenv
, python3
, fetchFromGitHub
, git
}:

{
  shake-tune = import ./shake-tune.nix {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  cartographer = import ./cartographer.nix {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  autotune-tmc = import ./autotune-tmc.nix {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  led-effect = import ./led-effect.nix {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  # Future plugins can be added here.
}
