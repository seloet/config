{ config, lib, pkgs, ... }:

{
  nix = {
    daemonCPUSchedPolicy = lib.mkForce "batch";
    daemonIOSchedClass = "idle";
    optimise.automatic = true;
    # nh owns collection on this host instead of the workstation's GC timer.
    gc.automatic = lib.mkForce false;
    settings = {
      trusted-users = [ "root" config.profiles.workstation.user "@wheel" ];
      max-jobs = lib.mkForce "auto";
      cores = lib.mkForce 0;
      auto-optimise-store = false;
      eval-cache = true;
      connect-timeout = 5;
      min-free = 5368709120;
      substituters = [ "https://cache.nixos-cuda.org" ];
      trusted-public-keys = [
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      ];
    };
  };

  programs.nh = {
    enable = true;
    clean = {
      enable = true;
      extraArgs = "--keep-since 7d --keep 5";
    };
  };

  boot.loader.systemd-boot.configurationLimit = 5;
  boot.initrd.compressorArgs = [ "-3" "-T0" ];
  boot.kernelParams = [ "iommu=pt" ];
  boot.extraModprobeConfig = lib.mkAfter ''
    options iwlmvm power_scheme=1
  '';

  boot.tmp = {
    useTmpfs = true;
    tmpfsSize = "50%";
  };

  powerManagement.cpuFreqGovernor = "performance";

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
    memoryMax = 10737418240;
  };

  # Use earlyoom rather than running two competing userspace OOM policies.
  systemd.oomd.enable = lib.mkForce false;
  services.earlyoom = {
    enable = true;
    freeMemThreshold = 5;
    freeSwapThreshold = 10;
    extraArgs = [
      "--avoid" "^(Hyprland|noctalia|systemd|dbus-broker|tailscaled|foot|ghostty)$"
      "--prefer" "^(cc1plus|ptxas|cicc|ld|Web Content|helium)$"
    ];
  };

  boot.kernel.sysctl = {
    "vm.swappiness" = lib.mkForce 100;
    "vm.vfs_cache_pressure" = 50;
    # Cap dirty writeback in bytes so the 5400 RPM root disk never stalls flushing multi-GB bursts.
    "vm.dirty_background_bytes" = lib.mkForce 33554432;
    "vm.dirty_bytes" = lib.mkForce 134217728;
    "vm.max_map_count" = 2147483642;
    "fs.inotify.max_user_watches" = 524288;
    "fs.inotify.max_user_instances" = 1024;
    "net.core.default_qdisc" = "cake";
    "net.core.netdev_max_backlog" = 16384;
    "net.ipv4.tcp_congestion_control" = "bbr";
    "net.ipv4.tcp_fastopen" = 3;
    "net.ipv4.tcp_mtu_probing" = 1;
    "net.ipv4.tcp_slow_start_after_idle" = 0;
  };

  # Load the scheduler and network modules before applying their settings.
  boot.kernelModules = [ "bfq" "sch_cake" "tcp_bbr" ];

  services.scx-loader = {
    enable = true;
    config = {
      default_sched = "scx_bpfland";
      default_mode = "Auto";
    };
  };

  services.bpftune.enable = true;
  services.resolved.enable = true;
  programs.gamemode.enable = true;

  services.ananicy = {
    enable = true;
    package = pkgs.ananicy-cpp;
    rulesProvider = pkgs.ananicy-rules-cachyos;
    # Keep desktop processes in their logind session so polkit can authorize them.
    settings = {
      apply_cgroup = false;
      cgroup_realtime_workaround = lib.mkForce false;
    };
    # Prevent cachyos nix.rules from overriding nix-daemon into SCHED_IDLE.
    extraRules = [
      { name = "nix-daemon"; type = "Heavy_CPU"; }
    ];
  };
  systemd.services.ananicy-cpp = {
    restartTriggers = [ config.environment.etc."ananicy.d".source ];
    # Default 16M MemoryHigh throttles ananicy-rules-cachyos (~17M) into zram.
    serviceConfig.MemoryHigh = lib.mkForce "64M";
  };
  services.irqbalance.enable = true;

  services.dbus.implementation = "broker";
  security.rtkit.enable = true;
  services.fstrim.enable = true;
  systemd.services.NetworkManager-wait-online.enable = lib.mkForce false;

  services.pipewire.extraConfig.pipewire."99-allowed-rates" = {
    "context.properties"."default.clock.allowed-rates" = [ 44100 48000 88200 96000 ];
  };

  services.journald.settings.Journal = {
    SystemMaxUse = "250M";
    RuntimeMaxUse = "64M";
  };

  # Enable multi-size THP (64kB/128kB) and shmem THP on madvise to lower TLB pressure without 2 MiB bloat.
  systemd.tmpfiles.rules = [
    "w /sys/kernel/mm/transparent_hugepage/shmem_enabled - - - - advise"
    "w /sys/kernel/mm/transparent_hugepage/hugepages-64kB/enabled - - - - madvise"
    "w /sys/kernel/mm/transparent_hugepage/hugepages-128kB/enabled - - - - madvise"
  ];

  environment.systemPackages = with pkgs; [
    mold
    sccache
    f3
  ];

  fileSystems."/".options = [ "noatime" "commit=60" ];
  services.udev.extraRules = ''
    # BFQ + 256 KiB readahead for rotational HDDs (avoid 8 MiB small-read amplification).
    ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq", ATTR{queue/read_ahead_kb}="256"
    # mq-deadline + 128 KiB readahead + rq_affinity=2 for SATA SSDs.
    ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline", ATTR{queue/read_ahead_kb}="128", ATTR{queue/rq_affinity}="2"
    # Disable SATA link power saving on desktop to eliminate wake-up latency.
    ACTION=="add", SUBSYSTEM=="scsi_host", KERNEL=="host*", ATTR{link_power_management_policy}="max_performance"
  '';
}
