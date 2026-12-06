{ pkgs, ... }:

# Dashy's Node server (./dashy.nix), with its config files kept in the
# stack.
#
# The service runs with DynamicUser, so its folder is
# /var/lib/private/dashy (/var/lib/dashy is a link to it). It holds
# conf.yml, any sub-page YAML, and config-backups/, where Dashy keeps the
# old file each time its editor saves a new one.

let
  dashy = pkgs.callPackage ./dashy.nix { };
  dataDir = "/var/lib/dashy";
  port = 4000;

  # Runs at each start as root ("+"), since /run/secrets is root's.
  #
  # - The first start writes a conf.yml with a link to the host's
  #   dashboard.
  # - Sign-in: when OIDC_ISSUER_URL and OIDC_CLIENT_ID are set, it writes
  #   them into conf.yml's appConfig.auth, where Dashy reads them. When they
  #   are unset again, it takes out what it wrote. .oidc-from-variables
  #   marks that the settings came from the variables, so OIDC set up by
  #   hand in conf.yml is left alone.
  prepare = pkgs.writeShellScript "dashy-prepare" ''
    set -eu
    value() { if [ -s "/run/secrets/$1" ]; then cat "/run/secrets/$1"; fi; }
    conf=${dataDir}/conf.yml
    marker=${dataDir}/.oidc-from-variables
    owner=$(stat -c %u:%g ${dataDir}/)

    if [ ! -e "$conf" ]; then
      dashboard=$(value HOMELAB_DASHBOARD_URL)
      cat > "$conf" <<EOF
    # Dashy's config. See https://dashy.to/docs/configuring and the stack's
    # README. Dashy reads it at each page load, so a change needs no restart.
    pageInfo:
      title: Dashy
    appConfig:
      theme: default
    sections:
      - name: Host
        items:
          - title: Dashboard
            description: homelab-ngx
            url: $dashboard
    EOF
      chown "$owner" "$conf"
      chmod 0644 "$conf"
    fi

    export ISSUER=$(value OIDC_ISSUER_URL)
    export CLIENT=$(value OIDC_CLIENT_ID)
    export ADMIN_GROUP=$(value OIDC_ADMIN_GROUP)
    yq=${pkgs.yq-go}/bin/yq
    edit() {
      $yq "$1" "$conf" > "$conf.new"
      chown "$owner" "$conf.new"
      chmod 0644 "$conf.new"
      mv "$conf.new" "$conf"
    }

    if [ -n "$ISSUER" ] && [ -n "$CLIENT" ]; then
      want="true|$ISSUER|$CLIENT|$ADMIN_GROUP"
      have=$($yq '.appConfig.auth | [.enableOidc // "", .oidc.endpoint // "", .oidc.clientId // "", .oidc.adminGroup // ""] | map(tostring) | join("|")' "$conf")
      if [ "$want" != "$have" ]; then
        edit '.appConfig.auth.enableOidc = true
          | .appConfig.auth.oidc.endpoint = strenv(ISSUER)
          | .appConfig.auth.oidc.clientId = strenv(CLIENT)
          | .appConfig.auth.oidc.scope = (.appConfig.auth.oidc.scope // "openid profile email groups")
          | (if strenv(ADMIN_GROUP) == "" then del(.appConfig.auth.oidc.adminGroup)
             else .appConfig.auth.oidc.adminGroup = strenv(ADMIN_GROUP) end)'
        echo "OIDC sign-in written to conf.yml"
      fi
      touch "$marker"
    elif [ -e "$marker" ]; then
      edit 'del(.appConfig.auth.enableOidc) | del(.appConfig.auth.oidc)
        | (if (.appConfig.auth | length) == 0 then del(.appConfig.auth) else . end)'
      rm -f "$marker"
      echo "OIDC sign-in taken out of conf.yml"
    fi
  '';
in
{
  systemd.services.dashy = {
    description = "Dashy";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    environment = {
      # Caddy and the health probe reach it on the stack's address.
      HOST = "0.0.0.0";
      PORT = toString port;
      USER_DATA_DIR = dataDir;
    };
    serviceConfig = {
      ExecStartPre = [ "+${prepare}" ];
      ExecStart = "${dashy}/bin/dashy";
      DynamicUser = true;
      StateDirectory = "dashy";
      WorkingDirectory = dataDir;
      Restart = "on-failure";
      RestartSec = 5;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
    };
  };
}
