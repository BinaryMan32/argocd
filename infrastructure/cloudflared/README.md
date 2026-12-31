# cloudflared

Runs a [Cloudflare Tunnel][tunnel] connector for each tunnel in `tunnels`, which exposes services
without opening any ports on the router.

| Tunnel | Domain | Cloudflare account | Gateway |
| --- | --- | --- | --- |
| `griffin` | `wildfreddy.net` | personal | `traefik-cloudflare` |
| `panakal-art-ltd` | `panakalartltd.com` | Panakal Art Ltd | `traefik-cloudflare-panakal-art-ltd` |

Both tunnels are named `griffin` in their Cloudflare account. The rest of this README uses
the `griffin` tunnel as the example.
Cloudflare terminates TLS using its free Universal SSL certificate, which covers
`wildfreddy.net` and `*.wildfreddy.net`, so services must use single level
subdomains such as `argocd-github-webhook.wildfreddy.net`.

```text
client → Cloudflare edge (TLS) → tunnel → cloudflared
  → traefik-cloudflare Service (web-cloudflare entrypoint)
  → traefik-cloudflare Gateway → HTTPRoute → service
```

* Each tunnel has its own Deployment `cloudflared-<tunnel>`, ConfigMap and credentials Secret.
  All of them forward to the same `web-cloudflare` entrypoint, but each one only forwards its own domain.
* The tunnel is [locally-managed][local]: routing rules are in
  [configmap.yaml](./templates/configmap.yaml) instead of the Cloudflare dashboard.
  All `*.wildfreddy.net` traffic is sent to Traefik, so routing for individual
  services is done by HTTPRoutes.
* [external-dns](../external-dns/) creates a proxied `CNAME` record pointing to
  the tunnel for each HTTPRoute attached to the `traefik-cloudflare` Gateway.
* Hostnames without a matching HTTPRoute return 404.
* cloudflared and external-dns are deployed by separate apps into the shared
  `cloudflare` namespace.
* A [NetworkPolicy](../traefik/templates/network-policy.yaml) only allows
  cloudflared to connect to the `web-cloudflare` entrypoint, since it trusts `X-Forwarded-For`.
* cloudflared's [NetworkPolicy](./templates/network-policy.yaml) allows tunnel connections to the
  Cloudflare edge addresses in `edgeCIDRs` in [values.yaml](./values.yaml).
  If Cloudflare changes those addresses, the tunnel shows as `Down` until `edgeCIDRs` is updated.

## Initial Setup

1. Install [cloudflared][install] locally.
2. Create the tunnel, choosing the `wildfreddy.net` zone when the browser opens.
   This writes the tunnel credentials to `~/.cloudflared/<UUID>.json`.

   ```sh
   cloudflared tunnel login
   cloudflared tunnel create griffin
   ```

3. Set `cloudflare.tunnelId` in [values.yaml](../infrastructure/values.yaml) to the tunnel UUID.
4. Run [create-sealed-secret-tunnel-credentials.sh](./create-sealed-secret-tunnel-credentials.sh) `griffin`
   to create the `cloudflared-griffin-tunnel-credentials` sealed secret.
   Then delete the local credentials file and `~/.cloudflared/cert.pem`.
   `cert.pem` can create and delete tunnels in the account, and can be recreated
   with `cloudflared tunnel login` when needed.
5. remove `~/.cloudflared`
6. uninstall `cloudflared`
7. [Block plain HTTP](#blocking-plain-http) in the `wildfreddy.net` zone.
8. Set up [external-dns](../external-dns/README.md).

## Adding a Tunnel

1. Create the tunnel as in [Initial Setup](#initial-setup), logging in to the
   Cloudflare account that owns the tunnel's domain.
2. Run [create-sealed-secret-tunnel-credentials.sh](./create-sealed-secret-tunnel-credentials.sh) `<tunnel>`
   to create the `cloudflared-<tunnel>-tunnel-credentials` sealed secret.
3. Add the tunnel to `tunnels` in [cloudflared.yaml](../infrastructure/templates/cloudflared.yaml),
   with its `tunnelId` and `domain`.
4. Add a Gateway for the tunnel to `cloudflare.gateways` in [traefik.yaml](../infrastructure/templates/traefik.yaml),
   with `target` set to `<tunnel UUID>.cfargotunnel.com`.
5. Add an [external-dns](../external-dns/README.md) instance for the Gateway.
   A domain in another Cloudflare account needs its own API token.
6. [Block plain HTTP](#blocking-plain-http) in the domain's zone.

## Blocking Plain HTTP

By default, Cloudflare accepts both HTTP and HTTPS, and sends both through the tunnel.
The tunnels only receive webhooks, so block HTTP instead of redirecting it to HTTPS.
This way a webhook configured with an `http://` URL fails, instead of sending each request
unencrypted before following the redirect.

This isn't managed by ArgoCD. In the [Cloudflare dashboard][dashboard], add a
[custom rule][custom-rules] to each zone:

* **Rule name**: `Block plain HTTP`
* **Field**: `SSL/HTTPS`, with **Value** switched off.
  The **Expression Preview** should show `(not ssl)`.
* **Choose action**: `Block`

Leave **Always Use HTTPS** off. The rule applies to every proxied hostname in the zone.

## Verification

In the [Cloudflare dashboard][dashboard], the tunnel is listed by name (`griffin`)
under **Networking** → **Tunnels**.
Since the tunnel is locally-managed, its routing rules can't be edited there, and
dashboard log streams aren't available.

Check that the tunnel connected:

```sh
kubectl -n cloudflare logs deployment/cloudflared-griffin | grep "Registered tunnel connection"
```

## Adding a Service

1. Add a listener to `cloudflare.gateways.traefik-cloudflare.listeners.http` in
   [traefik.yaml](../infrastructure/templates/traefik.yaml), using a hostname
   `<name>.{{ .Values.domain.public }}` and the service namespace.
2. Add an HTTPRoute with `parentRefs` set to Gateway `traefik-cloudflare` in namespace `traefik`.

Requests reach Traefik from cloudflared, so middlewares using the client IP
address must read it from `X-Forwarded-For`, for example
[github-webhook-ipallow-middleware.yaml](../argocd/github-webhook-ipallow-middleware.yaml).

[tunnel]: https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/
[local]: https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/do-more-with-tunnels/local-management/
[install]: https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/downloads/
[dashboard]: https://dash.cloudflare.com/
[custom-rules]: https://developers.cloudflare.com/waf/custom-rules/
