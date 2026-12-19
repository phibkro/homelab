/**
  Radicale's NixOS service settings and local state layout.
*/
{
  services.radicale = {
    enable = true;
    settings = {
      auth = {
        type = "htpasswd";
        htpasswd_filename = "/var/lib/radicale/users";
        htpasswd_encryption = "bcrypt";
      };
      storage.filesystem_folder = "/var/lib/radicale/collections";
    };
  };

  # Bootstrap the file so the operator can provision credentials on first run.
  systemd.tmpfiles.rules = [
    "f /var/lib/radicale/users 0640 radicale radicale - "
  ];
}
