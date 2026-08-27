{ lib
, buildEnv
, makeBinaryWrapper
, python3
, kalico
, plugins ? {}
}:

f:

buildEnv {
  name = "kalico-with-plugins-unstable-2025-01-28";

  paths = [ kalico ] ++ (f plugins);

  pathsToLink = [
    "/lib/python${lib.versions.majorMinor python3.version}/site-packages"
  ];

  nativeBuildInputs = [ makeBinaryWrapper ];

  # No binary to wrap - Kalico is a library module that's typically run via klipper service
  postBuild = "true";

  meta = with lib; {
    description = kalico.meta.description;
    longDescription = kalico.meta.longDescription or "";
    homepage = kalico.meta.homepage or "";
    maintainers = kalico.meta.maintainers or [];
    platforms = kalico.meta.platforms or [];
  };
}
