# LLDAP

[LLDAP](https://github.com/lldap/lldap) is a Light LDAP implementation for authentication.

## Users

`bootstrap/users.json` has the groups of each user. Their names and emails are in a
sealed secret with one entry per user. To add a user or change their details:

```sh
KUBESEAL_ARGS="--context griffin" ./create-sealed-secret-user-details.sh <user id>
```

To remove a user, delete them from `bootstrap/users.json` and delete their line from
`resources/sealed-secret-user-details.yaml`.

## References

- [LLDAP on Kubernetes](https://github.com/Evantage-WS/lldap-kubernetes)
- [Creating a Bootstrap Job](https://github.com/lldap/lldap/blob/main/example_configs/bootstrap/bootstrap.md#kubernetes-job)
- blog deploying [LLDAP on Kubernetes](https://blog.stonegarden.dev/articles/2025/01/lldap/)
