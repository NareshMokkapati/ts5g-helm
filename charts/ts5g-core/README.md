# TS5G Core Chart

`ts5g-core` is the central-core umbrella chart for distributed UPF deployments.
It deploys MongoDB and the control-plane NFs, including SMF, but intentionally
does not depend on the UPF chart.

```bash
helm dependency build charts/ts5g-core
helm install ts5g-core ./charts/ts5g-core -f environments/central-core/values.yaml
```

For the distributed SMF+UPF architecture, deploy this same chart with
`smf.enabled=false` for the central cluster, then deploy each regional
`smf-upf-pair` release.
