{ lib, fetchurl, cmake, ninja, cudaPackages_12_9, autoAddDriverRunpath }:

let
  cudaPackages = cudaPackages_12_9;
in

cudaPackages.backendStdenv.mkDerivation {
  pname = "strata-engine";
  version = "0.2.28";

  src = fetchurl {
    url = "https://github.com/Niko1221/Strata/archive/refs/tags/v0.2.28.tar.gz";
    hash = "sha256-VxmyU9QqTer2QusGM/SnWj+KySm5DWIiI+saXO1wOM0=";
  };

  postUnpack = ''sourceRoot="$sourceRoot/engine"'';
  nativeBuildInputs = [ cmake ninja cudaPackages.cuda_nvcc autoAddDriverRunpath ];
  buildInputs = [ cudaPackages.cuda_cudart cudaPackages.libcublas ];
  cmakeFlags = [
    (lib.cmakeBool "STRATA_ENABLE_CUDA" true)
    (lib.cmakeBool "STRATA_BUILD_TESTS" false)
    (lib.cmakeBool "STRATA_PORTABLE" true)
    (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" "75")
  ];
  buildFlags = [ "strata" ];
  installPhase = ''
    runHook preInstall
    install -Dm755 strata "$out/bin/strata"
    runHook postInstall
  '';
  meta = {
    description = "Strata CUDA inference engine";
    homepage = "https://github.com/Niko1221/Strata";
    license = lib.licenses.mit;
    mainProgram = "strata";
    platforms = [ "x86_64-linux" ];
  };
}
