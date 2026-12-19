/**
  Workstation application groups shared by its desktop sessions.
*/
{
  imports = [
    ../desktop/productivity.nix
    ../desktop/communication.nix
    ../desktop/research.nix
    ../creative/audio.nix
    ../creative/video.nix
  ];
}
