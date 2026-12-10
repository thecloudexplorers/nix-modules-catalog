{
  description = "nix-modules-catalog";

  outputs = _: {
    nixosModules =
      let
        # Needed to allow the module system to import these modules
        importModule = path: path;
      in
      {
        nix-base = importModule ./modules/nix/base.nix;
        localization-en_c = importModule ./modules/localization/en_c;
        localization-en_eu = importModule ./modules/localization/en_eu;
        localization-en_nl = importModule ./modules/localization/en_nl;
        localization-en_nl_euro = importModule ./modules/localization/en_nl/euro;
        localization-en_nl_utf8 = importModule ./modules/localization/en_nl/utf8;
        localization-nl_nl = importModule ./modules/localization/nl_nl;
        secure-boot-tpm = importModule ./modules/boot/secure-boot-tpm.nix;
        forgejo = importModule ./modules/services/forgejo.nix;
      };
  };
}
