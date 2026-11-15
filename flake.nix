{
  description = "gather - bootstrap git managed projects, their wiki and worktrees";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;

      systems = lib.systems.flakeExposed;

      version = (builtins.fromTOML (builtins.readFile ./pyproject.toml)).project.version;

      perSystem =
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          pythonPackages = pkgs.python314Packages;

          mkGather =
            {
              extraInputs ? [ ],
              mainProgram ? "gather",
            }:
            pythonPackages.buildPythonApplication {
              pname = "gather";
              inherit version;
              pyproject = true;
              src = self;
              nativeBuildInputs = [ pythonPackages.uv-build ];
              propagatedBuildInputs = [ pkgs.git ] ++ extraInputs;
              meta = {
                description = "CLI tool for bootstrapping git managed projects, their wiki and worktrees in a single opinionated way.";
                homepage = "https://github.com/Elbtalkessel/gather";
                license = lib.licenses.lgpl3;
                inherit mainProgram;
              };
            };
        in
        {
          packages = {
            default = mkGather { };
            gather-mcp = mkGather {
              extraInputs = [ pythonPackages.mcp ];
              mainProgram = "gather-mcp";
            };
          };

          apps = {
            default = {
              type = "app";
              program = "${self.packages.${system}.default}/bin/gather";
            };
            gather-mcp = {
              type = "app";
              program = "${self.packages.${system}.gather-mcp}/bin/gather-mcp";
            };
          };
        };

      perSystems = lib.genAttrs systems (system: perSystem system);
    in
    {
      packages = lib.mapAttrs (_: value: value.packages) perSystems;
      apps = lib.mapAttrs (_: value: value.apps) perSystems;
    };
}
