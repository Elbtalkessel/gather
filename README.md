# gather

`gather` bootstraps a git repository, its wiki, and isolated worktrees into one
opinionated, host-namespaced layout. It is the single entry point an agent (or a
human) runs before doing any work on a repo.

```sh
gather -u git@github.com:Elbtalkessel/gather.git -s                                         # clone the reference
gather -u git@github.com:Elbtalkessel/gather.git -w git@github.com:Elbtalkessel/pyshb.git   # combine wiki from multiple projects in a single ALL.md
gather -u git@github.com:Elbtalkessel/gather.git worktree -c feature/thing                  # create a worktree
```

## Installation

Requires Python 3.14+ and `git` on `PATH`. Two entry points are installed
together: the `gather` CLI and the `gather-mcp` stdio MCP server (`gather-mcp`
also needs the `mcp` extra).

### NixOS / Nix

```sh
nix run 'github:Elbtalkessel/gather' -- -u <owner>/<repo> -s      # Sync a repo
nix profile install 'github:Elbtalkessel/gather'                  # CLI
nix run 'github:Elbtalkessel/gather#gather-mcp'                   # MCP server
nix profile install 'github:Elbtalkessel/gather#gather-mcp'       # MCP server
```

Inside a checkout use `.` instead of the URL: `nix run .`, `nix profile install .`,
`nix run .#gather-mcp`, `nix profile install .#gather-mcp`.

Using flakes

```nix
# flake.nix
{
  description = "System configuration";
  inputs = {
    nixpkgs = {
      url = "github:nixos/nixpkgs/nixos-unstable";
    };
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    gather = {
      url = "git+https://github.com/Elbtalkessel/gather.git?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    {
      nixpkgs,
      home-manager,
      ...
    }@inputs:
    {
      # ...
    };
}
```

Example installing mcp plus cli tool.

```nix
# opencode.nix
{ gather, ... }:
{
  programs.opencode = {
    enable = true;
    settings = {
      mcp = {
        gather = {
          type = "local";
          command = [
            "${gather.packages.${pkgs.stdenv.hostPlatform.system}.gather-mcp}/bin/gather-mcp"
          ];
          environment = {
            # Optional url to a repository to include to ALL.md
            GATHER_INSTANCE_WIKI = "git@gitea.x.home.arpa:kb/gitea.git";
          };
          enabled = true;
        };
      };
    };
  };
  home = {
    packages = [
      gather.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };
}
```

### Regular users

```sh
# install both gather and gather-mcp
uv tool install --from "git+https://github.com/Elbtalkessel/gather.git" gather
uv tool uninstall gather
# or
pipx install "git+ssh://git@github.com:Elbtalkessel/gather.git"
```

Register `gather-mcp` as a stdio MCP server. opencode:

```json
{
  "mcp": {
    "gather": {
      "type": "local",
      "command": ["gather-mcp"],
      "enabled": true
    }
  }
}
```

## Why

On a self-hosted forge, every agent that touches a repo re-derives the same
three things by hand: where the checkout lives, how to pull the knowledge
(wikis), and where to put an isolated workspace. `gather` makes those decisions
once and enforces them everywhere:

- **One reference clone, read-only.** It stays on the default branch and is
  never edited. All work happens in a worktree, so concurrent agents share one
  object store instead of duplicating it.
- **The wiki is a first-class repository**, pulled with the same machinery as
  the repo, not a special case. Knowledge lives in the wiki, never scattered
  through the checkout.
- **Isolated worktrees.** One branch per change; a branch created or pushed in
  one worktree is immediately visible to the others.

## Layout

Under `$XDG_PROJECTS_DIR` (default `~/Projects`), paths are namespaced by host:

```
~/Projects/
  github.com/
    python/
      gather              # reference clone
      gather.wiki         # wiki (first-class sibling)
  worktrees/
    github.com/
      python/
        gather/
          feature/x       # worktrees
  .gather/                # derived artifacts (merged ALL.md)
```

The full remote address is the path: `git@github.com:Elbtalkessel/gather.git`
lives at `github.com/Elbtalkessel/gather`.

## Commands

- `-u, --url <url>` — a full git url or a `host/owner/repo` path. `--setup`
  accepts either: an existing checkout is updated, a missing one is cloned via
  https.
- `-s, --setup` — clone or update the reference repository. An existing clone
  is first healed back onto its default branch; a dirty clone (uncommitted
  changes) is refused with `git status` and a worktree hint unless `--force`
  discards the changes.
- `--sync` — fetch and fast-forward every repository (and wiki) under the
  scope, enforcing the same clean-and-on-default invariant.
- `--force` — with `--setup`/`--sync`, discard uncommitted changes in a dirty
  reference clone instead of refusing.
- `-w, --wiki [extra-url ...]` — sync the project wiki, the instance wiki (set
  `GATHER_INSTANCE_WIKI` to a wiki URL to merge one; none is merged by
  default), and any extra wikis, then merge every page into one `ALL.md` for
  drift-finding. Each page is prefixed with `----` and a `source:` line.
- `-i, --info` — print the resolved paths and remotes.
- `worktree -c <branch>` — create a worktree. It fetches first, tracks
  `origin/<branch>` when that remote branch exists (a PR branch, say), and syncs
  an existing worktree to the remote head instead of returning it stale.
- `worktree -r <branch>` — remove a worktree.

## Development

```sh
devenv shell      # provides python + uv + ruff + ty
uv sync           # install the project and its dev group (pytest)
pytest            # run the tests
ruff check .      # lint
ty check          # type check
```
