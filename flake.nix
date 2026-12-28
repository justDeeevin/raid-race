{
  inputs = {
    tack-resolve = {
      url = "github:manic-systems/tack?dir=.tack/default.nix";
      flake = false;
    };
    override = {
      url = "file:///dev/null";
      flake = false;
    };

    # BEGIN PINS
    crane.follows = "override";
    nixpkgs.follows = "override";
    # END PINS
  };

  outputs =
    args:
    let
      inputs =
        (import args.tack-resolve {
          resolverDir = ./.tack;
          overrides = args.tackOverrides or { };
          flakeInputs = removeAttrs args [
            "tack-resolve"
            "override"
          ];
        })
        // {
          inherit (args) self;
        };
    in
    import ./outputs.nix inputs;
}
