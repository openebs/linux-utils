{ pkgs ? import (import ./sources.nix).nixpkgs { } }:
let
  # The pinned nixpkgs of this repo, for builds that need a newer toolchain than the caller's pkgs may have.
  ownPkgs = import (import ./sources.nix).nixpkgs { };
  # Red Hat's FIPS scanner for OpenShift payloads and images (openshift/check-payload), named after what it does.
  # Built from its release, with this repo's nixpkgs as it needs Go >= 1.26.
  openshift-fips-scan = ownPkgs.buildGoModule rec {
    pname = "openshift-fips-scan";
    version = "0.4.3";
    src = ownPkgs.fetchFromGitHub {
      owner = "openshift";
      repo = "check-payload";
      rev = version;
      hash = "sha256-Deic+u6PWuGmTSQ38nqV9rNVMnmYg+9tfxORZOZ+65o=";
    };
    vendorHash = null;
    subPackages = [ "." ];
    doCheck = false;
    postInstall = ''
      mv $out/bin/check-payload $out/bin/openshift-fips-scan
    '';
  };
  # The fips-check.sh wrapper, with the tools it needs on its PATH. docker is the host's, as it needs its daemon.
  fips-check-sh = pkgs.writeShellApplication {
    name = "fips-check.sh";
    runtimeInputs = with pkgs; [ rpm go skopeo jq gnutar coreutils gnugrep gawk ];
    runtimeEnv = {
      FIPS_CHECK_OPENSHIFT_FIPS_SCAN_BIN = "${openshift-fips-scan}/bin/openshift-fips-scan";
    };
    text = builtins.readFile ../.github/actions/fips-check/fips-check.sh;
  };
in
pkgs.mkShellNoCC {
  name = "fips-check-shell";
  buildInputs = [
    fips-check-sh
    openshift-fips-scan
  ];

  passthru = { inherit openshift-fips-scan fips-check-sh; };
}
