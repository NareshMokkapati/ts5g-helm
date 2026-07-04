# TS5G SMF + UPF Pair Chart

`smf-upf-pair` is the regional site chart for distributed SMF+UPF deployments.
It deploys exactly one SMF chart and one UPF chart dependency by default.

```bash
helm dependency build charts/smf-upf-pair
helm install site-a ./charts/smf-upf-pair -f environments/smf-upf-sites/values-site-a.yaml
```

Each site values file owns its DNN, UE IP pool, slice mapping, PFCP endpoint,
N3/N4/N6 addresses, Multus attachments, and optional SR-IOV settings.
