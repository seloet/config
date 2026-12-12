{
  lib,
  stdenv,
  fetchFromGitHub,
  kernel,
  kernelModuleMakeFlags,
  gpuUnlockFirmware,
  python3,
}:

let
  version = "2.0.0-unstable-2026-10-26";
  nvVersion = "610.43.03";

  src = fetchFromGitHub {
    owner = "nlzy";
    repo = "turing-unlock";
    rev = "417f333263ff169e8f449c931b70db9dfd7b8ef4";
    hash = "sha256-70oNbxh0uEDFhUWe/nx9nYG1k2jZ1T7X3FZoYevW/F8=";
  };

  firmware = stdenv.mkDerivation {
    pname = "turing-unlock-firmware";
    inherit version src;

    nativeBuildInputs = [ python3 ];
    dontConfigure = true;

    buildPhase = ''
      runHook preBuild
      mkdir -p work/assets
      python3 - "${gpuUnlockFirmware}/lib/firmware/gpu-unlock/${nvVersion}" work/assets <<'PY'
import hashlib, importlib.util, shutil, sys
from pathlib import Path

src_fw = Path(sys.argv[1])
out_dir = Path(sys.argv[2])

expected = {
    "booter_load_tu102.bin": "51507de61777cf46f3703a084cdfa896c21f6bc0c8af8f245bd09b2e9c49bf54",
    "gsp_boot_desc_tu102.bin": "9e7cca2cfdc5ce601b0adba39967850046108df6c2d23fff95578ca3f0ccbe01",
    "gsp_boot_tu102.bin": "8765694cd38beaa4e2b8b1b83a31fb7aee6cb9d8b7c6bc7a86e6d931a3a056c2",
    "gsp_tu10x.bin": "73065619db9ec921d19fc4e519dd04d91a9199b525eaca9b257b89fb8c5ec52c",
    "sec2_bl_tu102.bin": "f21f1cfbb8fffa8067685314367fc4c50f3f84dd99eda7c19db4292d9269b9d9",
}
for name, digest in expected.items():
    data = (src_fw / name).read_bytes()
    actual = hashlib.sha256(data).hexdigest()
    assert actual == digest, f"{name} SHA-256 mismatch: {actual} != {digest}"
    shutil.copyfile(src_fw / name, out_dir / name)

spec = importlib.util.spec_from_file_location("generate_v67", "firmware/generate_v67.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
payload = mod.build_payload()
assert hashlib.sha256(payload).hexdigest() == mod.PAYLOAD_SHA256, "V67 payload SHA-256 mismatch"
(out_dir / "v67-tu102-610.43.03.bin").write_bytes(payload)
PY
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 work/assets/*.bin -t "$out/lib/firmware/turing-unlock/${nvVersion}"
      runHook postInstall
    '';

    meta = {
      description = "TU102 firmware assets for nlzy/turing-unlock";
      homepage = "https://github.com/nlzy/turing-unlock";
      license = lib.licenses.unfreeRedistributableFirmware;
      platforms = [ "x86_64-linux" ];
    };
  };
in
stdenv.mkDerivation {
  pname = "turing-unlock";
  inherit version src;

  sourceRoot = "${src.name}/kernel/turing_unlock";

  nativeBuildInputs = kernel.moduleBuildDependencies;

  makeFlags = kernelModuleMakeFlags ++ [
    "-C"
    "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    "M=$(PWD)"
    "INSTALL_MOD_PATH=${placeholder "out"}"
  ];

  buildFlags = [ "modules" ];
  installTargets = [ "modules_install" ];

  passthru = {
    inherit firmware;
  };

  meta = {
    description = "Linux kernel module to unlock full-rate FP16 Tensor Cores on NVIDIA Turing TU102 GPUs";
    homepage = "https://github.com/nlzy/turing-unlock";
    license = lib.licenses.gpl2Only;
    platforms = [ "x86_64-linux" ];
  };
}
