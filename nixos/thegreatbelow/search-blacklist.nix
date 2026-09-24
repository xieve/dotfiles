{
  config,
  lib,
  pkgs,
  ...
}:
let
  updateScript = pkgs.writeScript "yacy-update-spam-suppressor.py" ''
    import json
    import os
    import tempfile
    import urllib.request

    url = "https://raw.githubusercontent.com/NotaInutilis/Super-SEO-Spam-Suppressor/refs/heads/main/domains.txt"
    pathYacy = "auto.black"
    pathSearXNG = "blacklist.json"

    os.chdir(os.environ["RUNTIME_DIRECTORY"])

    with urllib.request.urlopen(url, timeout=60) as response:
        raw = response.read().decode("utf-8", errors="replace")

    lines = [
        line
        for line in raw.splitlines()
        if line and not line.startswith("#")
    ]

    blacklistYacy = "\n".join(f"{line}/*" for line in lines)
    blacklistJson = json.dumps([f"(.*\\.)?{line}$" for line in lines]) + "\n"

    for target, content in (
        (pathYacy, blacklistYacy),
        (pathSearXNG, blacklistJson),
    ):
        print(os.getcwd())
        fd, tmp_path = tempfile.mkstemp(dir=os.getcwd())
        try:
            with os.fdopen(fd, "w") as f:
                f.write(content)
            os.replace(tmp_path, target)
            os.chmod(target, 0o644)
        except Exception as e:
            os.unlink(tmp_path)
            raise e
  '';
in
{
  users.users.search-blacklist = {
    isSystemUser = true;
    group = "search-blacklist";
  };
  users.groups.search-blacklist = { };
  systemd.services."search-blacklist-update" = {
    description = "Update search engine blacklist";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe pkgs.python3} ${updateScript}";
      # try-reload-or-restart: if unit is running, reload or restart
      ExecStartPost =
        map (unit: "+${lib.getExe' pkgs.systemd "systemctl"} try-reload-or-restart --no-block ${unit}")
          [
            # "uwsgi.service"
            "podman-yacy.service"
          ];
      RuntimeDirectory = "search-blacklist";
      RuntimeDirectoryMode = "0755";
      RuntimeDirectoryPreserve = true;
      User = "search-blacklist";
      Group = "search-blacklist";

      CapabilityBoundingSet = null;
      DevicePolicy = "closed";
      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      NoNewPrivileges = true;
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectProc = "invisible";
      ProtectSystem = "strict";
      PrivateDevices = true;
      PrivateMounts = true;
      PrivateTmp = true;
      PrivateUsers = true;
      PrivateIPC = true;
      RemoveIPC = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      SystemCallArchitectures = "native";
      SystemCallErrorNumber = "EPERM";
      SystemCallFilter = [
        "@system-service"
        "~@privileged @resources"
      ];
    };
  };

  systemd.timers."search-blacklist-update" = {
    description = "Weekly update of search engine blacklist";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "Tue *-*-* 04:00:00";
      OnBootSec = "5min";
    };
  };
}
