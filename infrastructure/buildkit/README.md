# buildkit

[BuildKit](https://github.com/moby/buildkit) daemons which build container images for CI jobs,
with one StatefulSet for each architecture.

* It runs [rootless](https://github.com/moby/buildkit/blob/master/docs/rootless.md), but needs
  `Unconfined` seccomp and AppArmor profiles. The `baseline` pod security standard doesn't allow
  these, so it has its own namespace, which lets the namespaces of its clients enforce `baseline`.
* The cache volumes only hold the build cache, and can be deleted.

## Adding a client

Clients can run any build and share the same cache, so only add clients which trust each other.

1. Add the client's namespace and pods to `clients` in [values.yaml](./values.yaml).
   This allows its pods to connect, and its namespace to request a client certificate.
2. Create a certificate in the client's namespace, and mount its secret in the client's pods:

   ```yaml
   apiVersion: cert-manager.io/v1
   kind: Certificate
   metadata:
     name: buildkit-client-tls
   spec:
     secretName: buildkit-client-tls
     commonName: play-when-gitlab
     issuerRef:
       name: buildkit
       kind: ClusterIssuer
     privateKey:
       algorithm: ECDSA
       size: 256
     usages:
       - digital signature
       - client auth
   ```

3. If the client's namespace limits egress, allow connections to port 1234 in this namespace.
4. Connect to `tcp://buildkitd-<arch>.buildkit:1234`.
