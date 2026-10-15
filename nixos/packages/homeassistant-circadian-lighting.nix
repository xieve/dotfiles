{
  lib,
  fetchFromGitHub,
  buildHomeAssistantComponent,
  inputs,
}:
let
  src = inputs.home-assistant-component-circadian-lighting;
  domain = "circadian_lighting";
in
buildHomeAssistantComponent {
  inherit domain src;
  version = (lib.importJSON "${src}/custom_components/${domain}/manifest.json").version;
  owner = "claytonjn";
}
