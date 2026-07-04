# TS5G Helm Topology Refactor Review

This review records the repository changes required to support the three
mandatory TS5G deployment architectures without creating a new repository.

## Findings

Incorrect chart dependency design:

- `charts/ts5g` was the only umbrella chart. It could emulate multiple
  topologies with `*.enabled` flags, but it did not provide first-class chart
  boundaries for central core and regional SMF+UPF sites.
- Distributed UPF site values were shaped for the `ts5g` umbrella chart, while
  the required command installs the standalone `charts/upf` chart. Those values
  therefore did not map correctly to the chart being installed.
- Distributed SMF+UPF site values were also shaped for the `ts5g` umbrella
  chart. The required `charts/smf-upf-pair` umbrella chart did not exist.

Incorrect deployment topology implementation:

- Scenario 1 was present as `charts/ts5g` plus
  `environments/monolithic/values.yaml`.
- Scenario 2 was only represented as `charts/ts5g` with `upf.enabled=false`.
  It now has a dedicated `charts/ts5g-core` umbrella chart with no UPF
  dependency.
- Scenario 3 required central core without SMF and independent site releases
  containing exactly SMF and UPF. The site chart did not exist. It now exists as
  `charts/smf-upf-pair`.

## Updated Directory Tree

```text
ts5g-helm/
├── charts/
│   ├── mongodb/
│   ├── nrf/
│   ├── amf/
│   ├── smf/
│   ├── upf/
│   ├── ausf/
│   ├── udm/
│   ├── udr/
│   ├── pcf/
│   ├── chf/
│   ├── nssf/
│   ├── nef/
│   ├── n3iwf/
│   ├── webui/
│   ├── ts5g/
│   ├── ts5g-core/
│   └── smf-upf-pair/
└── environments/
    ├── monolithic/
    │   └── values.yaml
    ├── central-core/
    │   ├── values.yaml
    │   └── values-no-smf.yaml
    ├── upf-sites/
    │   ├── values-upf-site-a.yaml
    │   ├── values-upf-site-b.yaml
    │   └── values-upf-site-c.yaml
    └── smf-upf-sites/
        ├── values-site-a.yaml
        ├── values-site-b.yaml
        └── values-site-c.yaml
```

## Chart Responsibilities

`charts/ts5g` supports Scenario 1, monolithic. It contains MongoDB, NRF, AMF,
SMF, UPF, AUSF, UDM, UDR, PCF, CHF, NSSF, NEF, N3IWF, and WebUI in one Helm
release and one namespace.

`charts/ts5g-core` supports Scenario 2, central core for distributed UPF. It
contains MongoDB, NRF, AMF, SMF, AUSF, UDM, UDR, PCF, CHF, NSSF, NEF, N3IWF,
and WebUI. It intentionally has no UPF dependency.

`charts/upf` supports independent UPF site releases. The per-site values files
are now direct UPF chart values and include N3 address, N4 address, N6 address,
DNN, IP pool, PFCP endpoint, Multus configuration, and SR-IOV configuration.

`charts/smf-upf-pair` supports Scenario 3, regional SMF+UPF sites. It contains
only SMF and UPF dependencies. Each site values file owns DNN, IP pool, slice
mapping, PFCP configuration, and N3/N4/N6 configuration.

For Scenario 3 central core, deploy `charts/ts5g-core` with
`environments/central-core/values.yaml` plus
`environments/central-core/values-no-smf.yaml`.

## Dependency Model

| Chart | Dependencies |
|---|---|
| `ts5g` | `mongodb`, `nrf`, `udr`, `udm`, `ausf`, `nssf`, `pcf`, `chf`, `nef`, `amf`, `smf`, `n3iwf`, `upf`, `webui` |
| `ts5g-core` | `mongodb`, `nrf`, `udr`, `udm`, `ausf`, `nssf`, `pcf`, `chf`, `nef`, `amf`, `smf`, `n3iwf`, `webui` |
| `smf-upf-pair` | `smf`, `upf` |
| `upf` | none; standalone NF chart |

## NF Placement Matrix

| NF | Monolithic | Distributed UPF | Distributed SMF+UPF |
|---|---:|---:|---:|
| MongoDB | Yes | Central | Central |
| NRF | Yes | Central | Central |
| AMF | Yes | Central | Central |
| SMF | Yes | Central | No |
| SMF-Site | No | No | Site |
| UPF | Yes | Remote | Site |
| AUSF | Yes | Central | Central |
| UDM | Yes | Central | Central |
| UDR | Yes | Central | Central |
| PCF | Yes | Central | Central |
| CHF | Yes | Central | Central |
| NSSF | Yes | Central | Central |
| NEF | Yes | Central | Central |
| N3IWF | Yes | Central | Central |
| WebUI | Yes | Central | Central |

## Deployment Commands

Scenario 1, monolithic single cluster:

```bash
cd ts5g-helm
helm dependency build ./charts/ts5g
helm install ts5g ./charts/ts5g \
  -n ts5g --create-namespace \
  -f environments/monolithic/values.yaml
```

Scenario 2, central core plus independent UPF sites:

```bash
cd ts5g-helm
helm dependency build ./charts/ts5g-core
helm install ts5g-core ./charts/ts5g-core \
  -n ts5g-core --create-namespace \
  -f environments/central-core/values.yaml

helm install upf-a ./charts/upf \
  -n upf-site-a --create-namespace \
  -f environments/upf-sites/values-upf-site-a.yaml

helm install upf-b ./charts/upf \
  -n upf-site-b --create-namespace \
  -f environments/upf-sites/values-upf-site-b.yaml
```

Scenario 3, central core without SMF plus regional SMF+UPF sites:

```bash
cd ts5g-helm
helm dependency build ./charts/ts5g-core
helm install ts5g-core ./charts/ts5g-core \
  -n ts5g-core --create-namespace \
  -f environments/central-core/values.yaml \
  -f environments/central-core/values-no-smf.yaml

helm dependency build ./charts/smf-upf-pair
helm install site-a ./charts/smf-upf-pair \
  -n site-a --create-namespace \
  -f environments/smf-upf-sites/values-site-a.yaml

helm install site-b ./charts/smf-upf-pair \
  -n site-b --create-namespace \
  -f environments/smf-upf-sites/values-site-b.yaml

helm install site-c ./charts/smf-upf-pair \
  -n site-c --create-namespace \
  -f environments/smf-upf-sites/values-site-c.yaml
```

## Exact File Changes

Added:

- `charts/ts5g-core/Chart.yaml`
- `charts/ts5g-core/values.yaml`
- `charts/ts5g-core/README.md`
- `charts/smf-upf-pair/Chart.yaml`
- `charts/smf-upf-pair/values.yaml`
- `charts/smf-upf-pair/README.md`
- `environments/central-core/values-no-smf.yaml`
- `gitops/argocd/ApplicationSet-central-core.yaml`
- `TOPOLOGY-REFACTOR-REVIEW.md`

Refactored:

- `environments/upf-sites/values-upf-site-a.yaml`
- `environments/upf-sites/values-upf-site-b.yaml`
- `environments/upf-sites/values-upf-site-c.yaml`
- `environments/smf-upf-sites/values-site-a.yaml`
- `environments/smf-upf-sites/values-site-b.yaml`
- `environments/smf-upf-sites/values-site-c.yaml`
- `scripts/deploy-central-core.sh`
- `scripts/deploy-upf-site.sh`
- `scripts/deploy-smf-upf-site.sh`
- `scripts/health-check.sh`
- `scripts/validate.sh`
- `cicd/Jenkinsfile`
- `cicd/github-actions.yml`
- `cicd/gitlab-ci.yml`
- `gitops/argocd/ApplicationSet-upf-sites.yaml`
- `gitops/argocd/ApplicationSet-smf-upf-sites.yaml`
