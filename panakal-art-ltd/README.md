# Panakal Art Ltd

Deploys applications for Panakal Art Ltd to the `panakal-art-ltd-*` namespaces. For each environment, this chart creates the namespace,
an `AppProject`, and an `Application` which deploys `environments/<environment>` from the private
[panakal-art-ltd/argocd][argocd-repo] repository. That directory holds the environment's
`ApplicationSet`, which deploys the applications listed in its `applications.yaml`.

Applications are published through the Panakal Art Ltd [Cloudflare Tunnel](../infrastructure/cloudflared/README.md).
An `HTTPRoute` in either namespace can attach to the `panakal-art-ltd` listener of `Gateway`
`traefik-cloudflare-panakal-art-ltd` in namespace `traefik`, which accepts `*.panakalartltd.com`.
[external-dns](../infrastructure/external-dns/README.md) then creates a proxied record for the route's hostname.
Cloudflare's free certificate only covers one subdomain level, so use:

| Environment | Hostname |
| --- | --- |
| stage | `<app>-stage.panakalartltd.com` |
| prod | `<app>.panakalartltd.com` |

Both namespaces share the listener, so `ValidatingAdmissionPolicy`s reject routes with a hostname of the other environment.
external-dns leaves records it didn't create alone, such as the store's records and the
`restock-transfers-dev` dev tunnel record.

`NetworkPolicy` `default-deny` blocks all connections to and from every pod in the namespace, including DNS.
Each application's Helm chart needs its own `NetworkPolicy` to allow the connections it uses.

## Setup

The Panakal Art Ltd tunnel is part of the infrastructure project, see
[cloudflared](../infrastructure/cloudflared/README.md).

1. Create the private [panakal-art-ltd/argocd][argocd-repo] repository on GitHub.
2. Run [create-sealed-secret-github-app.sh](./panakal-art-ltd/create-sealed-secret-github-app.sh).
   It explains how to create a GitHub App in the organization with read-only access to
   repository contents, and seals its credentials as ArgoCD repository credential template
   `panakal-art-ltd-github-app`. This lets ArgoCD read every repository the app is installed on,
   including the Helm chart in each application's repository.
3. Run [create-sealed-secret-charts-read.sh](./panakal-art-ltd/create-sealed-secret-charts-read.sh).
   It seals the credentials ArgoCD uses to read released Helm charts in the private OCI repository
   `ghcr.io/panakal-art-ltd/charts`, as repository `panakal-art-ltd-charts-read`. Prod deploys
   the shopify-app chart from there. Use the token of the bot user that the cluster's `ghcr-read`
   image pull secret uses, see "Image Pull Secret" in the [panakal-art-ltd/argocd][argocd-repo] README.
4. Commit the sealed secrets, then run in this directory:

   ```sh
   kubectl apply -f project-app.yaml
   ```

## Access

Members of LLDAP group `argocd-panakal-art-ltd-ops` get the `ops` role of both projects:
read access plus sync and restarting deployments, see [argocd-rbac-cm.yaml](../infrastructure/argocd/argocd-rbac-cm.yaml).

[argocd-repo]: https://github.com/panakal-art-ltd/argocd
