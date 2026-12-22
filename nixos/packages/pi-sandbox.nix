# This assumes that pkgs is any linux. Won't work on Mac.
{
  pkgs,
  lib,
}:
let
  image = pkgs.dockerTools.buildImage {
    name = "pi-sandbox";
    tag = "latest";
    config = {
      Entrypoint = [ (lib.getExe' pkgs.pi-coding-agent "pi") ];
    };
  };
  fqn = "localhost/${image.imageName}:${image.imageTag}";
in
(pkgs.writeShellScriptBin "pi" ''
  mkdir --parents "$HOME/.pi"
  podman image exists '${fqn}' ||
    ${lib.getExe pkgs.podman} load < '${image}'
  podman image prune --force &
  ${lib.getExe pkgs.podman} run --rm --interactive --tty \
   --userns=keep-id \
   --volume "$PWD:$PWD" \
   --volume "$HOME/.pi:$HOME/.pi" \
   --volume "$HOME/.dotfiles/pi:$HOME/.dotfiles/pi" \
   --workdir "$PWD" \
   --env HOME="$HOME" \
   '${fqn}' "$@"
'')
