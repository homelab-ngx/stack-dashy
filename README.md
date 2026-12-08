# stack-dashy

[Dashy](https://dashy.to), a dashboard of links to your services with
status checks and widgets, as a stack for
[homelab-ngx](https://github.com/homelab-ngx/homelab-ngx). Its settings and
items are in one YAML file, `conf.yml`.

nixpkgs packages Dashy as `dashy-ui`: the web app alone, with the config
built in. This stack builds the same source and adds Dashy's Node server
(`dashy.nix`). The server reads `conf.yml` at each page load, saves what
you change in Dashy's editor, runs the status checks, and checks a sign-in
before it hands out the config.

## Getting started

1. Add the stack: `homelab stacks add github:homelab-ngx/stack-dashy`,
   or Add stack on the dashboard's Stacks page.
2. Decide who may open it (see below). To sign in through your OIDC
   provider, set its variables now.
3. Approve the grants and start the stack.
4. Open `https://dashy.<your domain>`. The first start writes a `conf.yml`
   with a link to the homelab dashboard.

## Who can open it

With no sign-in set, anyone who can reach `https://dashy.<your domain>`
can:

- see the page and every item on it;
- change the page in Dashy's editor and save it to `conf.yml`;
- have the stack fetch any address it can reach, through Dashy's status
  check and CORS proxy.

To stop saving from the page, set `preventWriteToDisk: true` under
`appConfig` in `conf.yml` and restart `dashy.service`.

### What Dashy's sign-in protects

With OIDC on, the server hands `conf.yml` (and any other YAML file in its
folder) only to a browser that sends a valid ID token from your provider.
Without one it gets the sign-in settings alone. Saving, status checks,
the CORS proxy and the system info widget need a token too.

It does not protect the apps your items point to: each keeps its own
sign-in, or has none. Dashy's own files (its JavaScript, icons and
`/healthz`) are public.

Dashy also has a login form of its own, with users and password hashes
under `appConfig.auth.users`. That check runs in the browser only. The
server still sends the whole `conf.yml`, hashes included, to anyone who
asks for it, so don't rely on it to keep the page private.

## Sign in through your OIDC provider

Dashy signs in from the browser, as a public client with PKCE, so the
provider gives it a client ID and no secret. Any provider that serves
`/.well-known/openid-configuration` and lets a browser on another address
call its token and userinfo endpoints (CORS) works.

1. In your provider, add a public client with the redirect URL
   `https://dashy.<your domain>`, with no path.
2. Dashy asks for the scopes `openid profile email groups` and shows the
   `preferred_username` claim (else `email`) as the signed-in user.
3. Set `OIDC_ISSUER_URL` to the `issuer` its discovery document names
   (such as `https://auth.example.com`), and `OIDC_CLIENT_ID`, on the
   stack's Settings page or with
   `homelab stacks var set dashy <NAME> --value-stdin`.
4. Restart `dashy.service` on the stack's page, or with
   `homelab services restart dashy-dashy`. At start the stack writes the
   values into `conf.yml` under `appConfig.auth`, and Dashy reads them.

Every account the provider lets through sees the same page. Limit who may
use the client in your provider.

Saving from the page then needs an admin. Set `OIDC_ADMIN_GROUP` to a
group your provider puts in the `groups` claim of the ID token; its
members may save. Without it, no one can save from the page, and you edit
`conf.yml` on the host.

Unset the variables and restart to turn the sign-in off; the stack takes
out what it wrote. OIDC you set up by hand in `conf.yml` is left alone
while the variables are unset. A scope you set there is kept too.

A provider served by the same host, or on the internet, needs no grant.
One elsewhere on your network needs an egress grant:
`homelab stacks egress add dashy <address> 443/tcp`.

## Edit the page

Use the editor on the page, or edit the file as root in the stack:
`/var/lib/private/dashy/conf.yml`, on the host
`/var/lib/homelab/appdata/stacks/dashy/root/var/lib/private/dashy/conf.yml`.
Dashy reads it at each page load, so an item needs no restart. A change
under `appConfig.auth`, or to `preventWriteToDisk`, needs a restart of
`dashy.service`. Each save from the editor keeps the file it replaced in
`config-backups/`. The [Dashy docs](https://dashy.to/docs/configuring)
describe each setting.

## An item for another stack

An item is a link. With `statusCheck: true`, the stack requests the item's
URL and shows whether it answered. A stack's route, at
`https://<label>.<your domain>`, goes through the host's Caddy and needs no
grant:

```yaml
sections:
  - name: Stacks
    items:
      - title: Immich
        url: https://immich.example.com
        statusCheck: true
```

To check a stack by its own address instead, link the two
(`homelab stacks link add dashy <stack>`, or Other stacks on the stack's
Access page) and set `statusCheckUrl: http://<stack>:<port>`. A device on
your network needs an egress grant:
`homelab stacks egress add dashy <address> <port>/tcp`.

## Backup and restore

The backup holds the config folder: `conf.yml`, any other YAML file
there, and `config-backups/`.

To restore, or to move an existing install in:

1. Stop `dashy.service` on the stack's page.
2. Restore the folder from your backup, or copy an existing install's
   `user-data/` folder there.
3. Start the service. If the OIDC variables are set, the stack writes
   them into the restored `conf.yml` again.

<!-- manifest:start -->
<!-- Made from homelab-stack.json. Change the manifest, not these lines. -->

Dashy personal dashboard for links, status checks and widgets.

## Services

- [Dashy](https://dashy.to) (`dashy.service`): Self-hosted personal dashboard with status checks, widgets, themes and a web editor.

## Grants

You approve each of these before the stack starts.

- Route: `dashy.<your domain>` to port 4000 in the stack.

## Variables

| Name | Kind | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `OIDC_ISSUER_URL` | env | no |  | Your OIDC provider's issuer URL, such as https://auth.example.com. Set it with OIDC_CLIENT_ID to sign in through the provider. Unset, the page is open to anyone who reaches it. |
| `OIDC_CLIENT_ID` | env | no |  | The client ID the provider gave Dashy. Dashy is a public client, so there is no secret. |
| `OIDC_ADMIN_GROUP` | env | no |  | With OIDC on, the group (from the groups claim) whose members may save changes in Dashy's editor. |

## Backup

The stack recommends these folders. None is backed up until you add it to a backup.

- Dashy config: `/var/lib/private/dashy` in the stack.

## Health

An update is kept when all of this holds, and rolled back when it does not.

- `dashy.service` is active.
- Port 4000 answers at `/healthz`.

Manifest version 1.1, built with nixpkgs `nixos-unstable`. Runs on [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

<!-- manifest:end -->

## License

MIT, see [LICENSE](LICENSE).
