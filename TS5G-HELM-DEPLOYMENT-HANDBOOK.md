# TS5G Helm Deployment Handbook

This handbook explains how to operate the generated TS5G Helm repository at `ts5g-helm/`. It is written for an operator who understands Docker, CI/CD, and Kubernetes basics but has not yet run a Helm-managed 5G Core. The repository is already generated; this document does not create new charts. It explains how to use what is present, how to modify the right values files for each topology, how to deploy and verify releases, and how to run day-2 operations without guessing.

The repo supports three primary deployment models: monolithic TS5G in one cluster, central core plus remote UPF sites, and distributed SMF plus UPF sites. The monolithic umbrella chart is `charts/ts5g`, the central-core umbrella chart is `charts/ts5g-core`, standalone UPF sites use `charts/upf`, and regional SMF+UPF sites use `charts/smf-upf-pair`. The default image registry is `192.168.13.141:5000`, TS5G image tag is `20250917`, and MongoDB image tag is `15.6.0`. Treat those values as placeholders for your platform registry and tested release version.

## Operator Mental Model

A TS5G Helm deployment has four layers. The Kubernetes layer provides Namespaces, Pods, Services, ConfigMaps, Secrets, NetworkPolicies, storage, RBAC, metrics, and optional Multus or SR-IOV. The Helm layer renders the charts, applies values, manages releases, and records revision history for upgrade and rollback. The TS5G layer is the telecom service graph: NRF, MongoDB, UDR, UDM, AUSF, NSSF, PCF, CHF, NEF, AMF, SMF, N3IWF, UPF, and WebUI. The operations layer is how you promote images, change site values, deploy with scripts or CI/CD, observe health, and recover when something fails.

A safe production workflow is: edit the correct environment values file, render locally with `helm template`, lint with `helm lint`, review the manifest diff in CI or GitOps, deploy with `helm upgrade --install` or GitOps sync, verify Pods and Services, then check NF registration and traffic-plane connectivity. Never begin by editing templates unless the required Kubernetes object itself is missing. Most everyday changes belong in values files.
## Section 1: Kubernetes Basics For TS5G

### Pod

A Pod is the smallest runnable Kubernetes unit. In TS5G each NF replica runs as a Pod created from its chart. For example an AMF replica is a Pod with the AMF container, mounted config, probes, service account, and optional Multus annotations.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get pod -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### Deployment

A Deployment manages stateless replicated Pods. Most TS5G NFs render as Deployments, so Helm changes to image tags, config, resources, or labels roll out through Deployment controllers.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get deployment -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### StatefulSet

A StatefulSet manages Pods with stable names and storage. The generated MongoDB chart renders a StatefulSet because database replicas need stable identity and persistent storage.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get statefulset -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### Service

A Service gives Pods a stable DNS name and virtual IP. TS5G charts create Services such as release-name-nrf for SBI traffic and release-name-amf for AMF HTTP plus N2/SCTP ports.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get service -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### ConfigMap

A ConfigMap stores non-secret configuration. Each NF chart renders a ConfigMap containing an nf.yaml file from values.yaml under config.data.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get configmap -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### Secret

A Secret stores sensitive values such as passwords and TLS material. The charts can create an Opaque Secret from secret.stringData or consume externalSecretName.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get secret -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### Namespace

A Namespace separates releases and policy scope. Scenario files use namespaces such as ts5g-monolithic, ts5g-central-core, ts5g-upf-site-a, and ts5g-smf-upf-site-a.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get namespace ts5g` or `kubectl get all -n ts5g`. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### PersistentVolume

A PersistentVolume is cluster storage made available by the platform. MongoDB persistence consumes PV capacity through PVCs.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get pv` and then maps bound volumes back to TS5G PVCs. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### PersistentVolumeClaim

A PVC is an application request for storage. MongoDB uses persistence.size, storageClassName, and accessMode to request database storage.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get pvc -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### Ingress

Ingress exposes HTTP services from outside the cluster. This repo does not ship a dedicated Ingress template; WebUI exposure is expected through Service type, ingress controller additions, or external platform configuration.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get ingress -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### RBAC

Role Based Access Control limits API permissions. Each chart can create a Role and RoleBinding allowing its ServiceAccount to read ConfigMaps, Secrets, Services, Endpoints, and Pods.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get role,rolebinding -n ts5g` and checks ServiceAccount bindings. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### NetworkPolicy

NetworkPolicy constrains traffic. Each chart has a per-NF policy, and security/network-policies contains deny-all and allow rules for NF, WebUI, RAN, UPF, and external traffic.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get networkpolicy -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### ServiceAccount

A ServiceAccount is the Kubernetes identity for a Pod. TS5G charts create one per NF unless serviceAccount.create is disabled.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get serviceaccount -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### HPA

HorizontalPodAutoscaler adjusts replica count from CPU and memory metrics. Generated charts support autoscaling.enabled with minReplicas, maxReplicas, CPU target, and memory target.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get hpa -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### PDB

PodDisruptionBudget protects availability during voluntary disruption. Generated charts support pdb.enabled and minAvailable so maintenance does not evict every replica at once.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get pdb -n ts5g` where the resource type exists in the cluster. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### Multus

Multus attaches extra network interfaces to Pods. TS5G uses it for telecom planes such as N2, N3, N4, N6, and N9 when the default Pod network is not enough.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get network-attachment-definitions.k8s.cni.cncf.io -n ts5g` and Pod annotations. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

### SR-IOV

SR-IOV exposes NIC virtual functions to Pods for high-performance packet I/O. UPF deployments use SR-IOV when N3/N6 throughput requires near-native networking.

Operational example: when deploying `charts/ts5g` with `environments/monolithic/values.yaml`, Helm renders TS5G Kubernetes resources into the target Namespace. An operator verifies this concept with `kubectl get sriovnetwork,sriovnetworknodepolicy -A` on clusters that install the SR-IOV operator CRDs. For telecom workloads, remember that Kubernetes readiness is necessary but not sufficient; a Pod can be Ready while the NF still has not registered to NRF or while N3/N4/N6 routing is broken.

## Section 2: Helm Basics

A Helm chart is a package of Kubernetes templates and default values. In this repository each NF is a chart under `charts/<nf>`, `charts/ts5g` is the monolithic umbrella chart, `charts/ts5g-core` is the central-core umbrella chart, and `charts/smf-upf-pair` is the regional site umbrella chart. A release is an installed instance of a chart. You can install the same chart multiple times with different release names and values, which is how the repository models central and site deployments.

`values.yaml` is the input data for templates. The default values in each chart are suitable for generated defaults, while `environments/*/values.yaml` files are scenario overrides. Templates are files under `templates/` that render Kubernetes YAML. `Chart.yaml` describes chart metadata, version, appVersion, keywords, maintainers, and dependencies. Dependency charts are child charts listed in umbrella `Chart.yaml` files; each has a `condition` like `smf.enabled` or `upf.enabled`. Helper templates such as `_helpers.tpl` centralize labels, names, and image strings.

Core Helm commands used here:

```bash
cd ts5g-helm
helm dependency build charts/ts5g
helm lint charts/ts5g
helm template ts5g charts/ts5g -f environments/monolithic/values.yaml
helm upgrade --install ts5g charts/ts5g -n ts5g --create-namespace -f environments/monolithic/values.yaml
helm status ts5g -n ts5g
helm history ts5g -n ts5g
helm rollback ts5g 1 -n ts5g
helm uninstall ts5g -n ts5g
```

If all NFs are stuck in `Init:0/1` and `ts5g-mongodb-0` is `Pending`, MongoDB is
not schedulable yet and every other NF is waiting correctly. The most common
cause in a lab cluster is no default dynamic StorageClass. The monolithic values
file in this repository now defaults MongoDB to a single ephemeral instance so a
lab install can start without PVC provisioning. If a previous install already
created a persistent MongoDB StatefulSet, uninstall and remove the pending PVCs
before reinstalling:

```bash
helm uninstall ts5g -n ts5g || true
kubectl delete pvc -n ts5g -l app.kubernetes.io/component=mongodb --ignore-not-found
helm upgrade --install ts5g charts/ts5g -n ts5g --create-namespace -f environments/monolithic/values.yaml
```

For production, keep MongoDB persistent by adding
`-f environments/monolithic/values-production-storage.yaml` and setting
`mongodb.persistence.storageClassName` to a real StorageClass in that file.

`helm install` creates a new release. `helm upgrade` changes an existing release. `helm upgrade --install` is idempotent and is the preferred operational command. `helm rollback` returns to a previous stored revision. `helm template` renders manifests without applying them; use it before every material change. `helm lint` catches chart structure errors. `helm dependency update` or `helm dependency build` prepares child chart archives from the file dependencies.

Helm values precedence matters. Chart defaults load first, then environment files, then additional `-f` files in order, then `--set` values. Production changes should usually be committed to an environment values file rather than hidden in `--set`, because Git history becomes the source of truth. Use `--set` only for temporary experiments or emergency overrides that are later committed properly.

## Section 3: Repository Walkthrough

```text
ts5g-helm/
├── charts
├── environments
├── networking
├── security
├── observability
├── gitops
├── cicd
├── scripts
└── docs
```

`charts/` contains the Helm charts. Platform engineers and Helm maintainers modify this directory when Kubernetes resources or default chart behavior must change. Application operators usually change `environments/` instead.

`environments/` contains scenario-specific values files. This is the main operator surface. Monolithic deployments use `environments/monolithic/values.yaml`; central core deployments use `environments/central-core/values.yaml`; remote UPF-only sites use `environments/upf-sites/values-upf-site-a.yaml` and siblings; distributed SMF+UPF sites use `environments/smf-upf-sites/values-site-a.yaml` and siblings.

`networking/` contains platform network prerequisites: MetalLB address pools, Multus NetworkAttachmentDefinitions for N2/N3/N4/N6/N9, and SR-IOV operator resources. Network/platform teams modify these files to match NIC names, VLANs, IP ranges, CNI type, and cluster-specific namespaces.

`security/` contains NetworkPolicy, Pod Security Standards namespace labels, RBAC, and cert-manager TLS examples. Security/platform teams modify these files for cluster policy, mTLS, and namespace isolation.

`observability/` contains Prometheus, Grafana, Loki, Promtail, Tempo, and OpenTelemetry examples. SRE teams modify these files when integrating with the monitoring stack.

`gitops/` contains ArgoCD ApplicationSets and FluxCD manifests. GitOps owners modify repo URLs, chart source locations, target revisions, clusters, namespaces, and synchronization policy.

`cicd/` contains Jenkins, GitHub Actions, and GitLab CI examples. DevOps teams modify these pipelines for build agents, credentials, image promotion, security scanning, Helm packaging, and deployment gates.

`scripts/` contains convenience commands for validation, deployment, health checks, rollback, and cleanup. Operators use these for manual deployments and as references for CI/CD stages.

`docs/` contains existing lightweight reference docs. This handbook is the complete operational guide and should be treated as the starting point for new operators.

## Section 4: Every File Explanation

The repository is generated, so many chart files share a pattern. This section explains every important file and the pattern behind repeated files.

### Top-Level Files

`README.md` provides a short repository summary, default registry and tag, and the supported scenarios. Modify it when the repository purpose, supported scenarios, or default image information changes.

`Makefile` is the automation entry point if your team uses make targets. Typical changes add shortcuts for lint, render, test, package, and deploy.

`.gitignore` defines files that should not be committed. Modify it when local rendered output, chart packages, secrets, or editor files must be ignored.

### Chart Directories

`charts/ts5g/Chart.yaml` defines the umbrella chart metadata and file dependencies. It lists each child chart with `repository: file://../<chart>` and a condition such as `amf.enabled`. Modify this file when adding or removing an NF chart, changing chart versions, or changing umbrella metadata.

`charts/ts5g/values.yaml` defines global defaults and child chart enablement, replica counts, images, ServiceMonitor, autoscaling, and PDB defaults. Modify it for global baseline defaults, but prefer environment values for scenario-specific deployment decisions.

`charts/ts5g/README.md` is the chart-level usage note. Update it when the umbrella chart deployment interface changes.

`charts/ts5g/templates/NOTES.txt` prints Helm post-install notes. Modify it to show release-specific commands or endpoints after deployment.

`charts/ts5g-core/Chart.yaml` defines the central-core umbrella chart for distributed-UPF deployments. It depends on MongoDB and all control-plane NFs, including SMF, and intentionally excludes UPF.

`charts/ts5g-core/values.yaml` contains central-core default enablement. Use `environments/central-core/values.yaml` for Scenario 2, and add `environments/central-core/values-no-smf.yaml` for Scenario 3 central core.

`charts/smf-upf-pair/Chart.yaml` defines the regional site umbrella chart for Scenario 3. It depends only on SMF and UPF.

`charts/smf-upf-pair/values.yaml` contains defaults for a paired SMF and UPF site. Site-specific DNN, slice, PFCP, IP pool, N3, N4, N6, Multus, and SR-IOV settings belong in `environments/smf-upf-sites/values-site-*.yaml`.

`charts/mongodb/Chart.yaml` defines metadata for the MONGODB chart. Purpose: MongoDB data store for subscriber/profile/session-related TS5G state. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/mongodb/values.yaml` defines operational defaults for MONGODB: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/mongodb/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/mongodb/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/mongodb/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/mongodb/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/mongodb/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/mongodb/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/mongodb/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/mongodb/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/mongodb/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/mongodb/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/mongodb/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/mongodb/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/nrf/Chart.yaml` defines metadata for the NRF chart. Purpose: Network Repository Function used for service registration and discovery. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/nrf/values.yaml` defines operational defaults for NRF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/nrf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/nrf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/nrf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/nrf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/nrf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/nrf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/nrf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/nrf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/nrf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/nrf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/nrf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/nrf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/udr/Chart.yaml` defines metadata for the UDR chart. Purpose: Unified Data Repository for subscriber and policy data access. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/udr/values.yaml` defines operational defaults for UDR: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/udr/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/udr/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/udr/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/udr/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/udr/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/udr/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/udr/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/udr/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/udr/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/udr/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/udr/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/udr/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/udm/Chart.yaml` defines metadata for the UDM chart. Purpose: Unified Data Management function for subscriber data logic. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/udm/values.yaml` defines operational defaults for UDM: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/udm/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/udm/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/udm/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/udm/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/udm/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/udm/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/udm/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/udm/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/udm/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/udm/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/udm/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/udm/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/ausf/Chart.yaml` defines metadata for the AUSF chart. Purpose: Authentication Server Function for UE authentication workflows. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/ausf/values.yaml` defines operational defaults for AUSF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/ausf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/ausf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/ausf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/ausf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/ausf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/ausf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/ausf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/ausf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/ausf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/ausf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/ausf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/ausf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/nssf/Chart.yaml` defines metadata for the NSSF chart. Purpose: Network Slice Selection Function for S-NSSAI and slice selection. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/nssf/values.yaml` defines operational defaults for NSSF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/nssf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/nssf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/nssf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/nssf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/nssf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/nssf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/nssf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/nssf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/nssf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/nssf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/nssf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/nssf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/pcf/Chart.yaml` defines metadata for the PCF chart. Purpose: Policy Control Function for policy decisions. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/pcf/values.yaml` defines operational defaults for PCF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/pcf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/pcf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/pcf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/pcf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/pcf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/pcf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/pcf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/pcf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/pcf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/pcf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/pcf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/pcf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/chf/Chart.yaml` defines metadata for the CHF chart. Purpose: Charging Function for charging records and charging policy integration. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/chf/values.yaml` defines operational defaults for CHF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/chf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/chf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/chf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/chf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/chf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/chf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/chf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/chf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/chf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/chf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/chf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/chf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/nef/Chart.yaml` defines metadata for the NEF chart. Purpose: Network Exposure Function for controlled API exposure. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/nef/values.yaml` defines operational defaults for NEF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/nef/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/nef/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/nef/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/nef/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/nef/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/nef/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/nef/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/nef/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/nef/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/nef/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/nef/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/nef/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/amf/Chart.yaml` defines metadata for the AMF chart. Purpose: Access and Mobility Management Function; terminates N2/SCTP toward RAN. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/amf/values.yaml` defines operational defaults for AMF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/amf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/amf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/amf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/amf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/amf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/amf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/amf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/amf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/amf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/amf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/amf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/amf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/smf/Chart.yaml` defines metadata for the SMF chart. Purpose: Session Management Function; controls PDU sessions and N4/PFCP toward UPF. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/smf/values.yaml` defines operational defaults for SMF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/smf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/smf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/smf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/smf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/smf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/smf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/smf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/smf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/smf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/smf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/smf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/smf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/n3iwf/Chart.yaml` defines metadata for the N3IWF chart. Purpose: Non-3GPP Interworking Function. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/n3iwf/values.yaml` defines operational defaults for N3IWF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/n3iwf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/n3iwf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/n3iwf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/n3iwf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/n3iwf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/n3iwf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/n3iwf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/n3iwf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/n3iwf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/n3iwf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/n3iwf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/n3iwf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/upf/Chart.yaml` defines metadata for the UPF chart. Purpose: User Plane Function; handles N3 GTP-U, N4 PFCP, N6 data network traffic. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/upf/values.yaml` defines operational defaults for UPF: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/upf/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/upf/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/upf/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/upf/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/upf/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/upf/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/upf/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/upf/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/upf/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/upf/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/upf/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/upf/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

`charts/webui/Chart.yaml` defines metadata for the WEBUI chart. Purpose: Web management UI for TS5G operations. Modified when chart version, appVersion, keywords, maintainer, or description changes. Typical change: bump `version` when templates or values interface changes, and bump `appVersion` when the TS5G component image version changes.

`charts/webui/values.yaml` defines operational defaults for WEBUI: replica count, image registry/repository/tag, ServiceAccount, RBAC, Pod and container security contexts, Service ports, config file mount path, generated NF configuration, environment variables, Secret handling, dependency wait list, probes, resources, autoscaling, PDB, ServiceMonitor, NetworkPolicy, TLS, persistence, host networking, Multus, SR-IOV, hugepages, DPDK, node placement, tolerations, and affinity. Modified when changing image tags, resources, NF config, ports, scaling, network attachment, or security settings for this component.

`charts/webui/README.md` documents the generated chart. Update it when the values interface or component behavior changes.

`charts/webui/templates/_helpers.tpl` defines names, labels, selector labels, service account name, and image helper logic. Modify only when naming conventions or label contracts change.

`charts/webui/templates/configmap.yaml` renders the component config file from `config.data`. Modify values first; edit the template only if the config delivery mechanism changes.

`charts/webui/templates/deployment.yaml` renders the workload. For MongoDB this pattern renders a StatefulSet; for most NFs it renders a Deployment. It wires image, ports, env vars, ConfigMap mount, optional PVC, probes, resources, init dependency waits, Multus annotations, service account, and security context. Modify carefully because this is high blast-radius chart behavior.

`charts/webui/templates/service.yaml` renders the Kubernetes Service and exposes HTTP/SBI, metrics, and any telecom-specific extra ports. Modified when service type, annotations, or port model changes.

`charts/webui/templates/secret.yaml` renders an optional Secret unless `externalSecretName` is set. Use an external secret manager in production when possible instead of committing real secrets.

`charts/webui/templates/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` render the component identity and local RBAC. Modified when API permissions must change.

`charts/webui/templates/networkpolicy.yaml` renders a per-component NetworkPolicy when enabled. Modify values for simple ingress source changes; edit template only for a different policy model.

`charts/webui/templates/hpa.yaml` renders autoscaling/v2 HPA. Modified when the scaling metric model changes beyond CPU and memory.

`charts/webui/templates/pdb.yaml` renders a PodDisruptionBudget. Modified when disruption policy needs maxUnavailable or custom selectors.

`charts/webui/templates/servicemonitor.yaml` renders a Prometheus Operator ServiceMonitor. Modified when scrape endpoints or labels change.

`charts/webui/templates/NOTES.txt` prints post-deployment hints for this component. Modified when operator commands or service names change.

### Environment Files

`environments/monolithic/values.yaml` enables MongoDB and all TS5G NFs in one namespace. Modify this for a single-cluster lab, staging, or compact production deployment. Typical changes: namespace, registry, image tag, MongoDB persistence size, AMF N2 settings, SMF/UPF references, UPF network attachments, resources, and replica counts.

`environments/central-core/values.yaml` enables the core control-plane and disables UPF. Modify this when the central cluster runs MongoDB, NRF, UDR, UDM, AUSF, NSSF, PCF, CHF, NEF, AMF, SMF, N3IWF, and WebUI while UPFs live remotely. Typical changes: public or routed NRF/SMF addresses, AMF RAN reachability, SMF PFCP reachability to remote UPFs, and central resources.

`environments/upf-sites/values-upf-site-a.yaml`, `values-upf-site-b.yaml`, and `values-upf-site-c.yaml` define remote UPF-only releases for the standalone `charts/upf` chart. Modify one file per remote site. Required changes are N3/N4/N6 addresses, network attachment, IP pools, DNN, PFCP endpoint, route to SMF, route to NRF if UPF registers directly, resources, node selector, and SR-IOV settings.

`environments/smf-upf-sites/values-site-a.yaml`, `values-site-b.yaml`, and `values-site-c.yaml` define distributed site releases where SMF and UPF run together at the site and the remaining core stays central. Modify one file per region/site. Required changes are SMF NRF URI, local UPF address, DNN, slice, N3/N4/N6 interfaces, and routing back to central SBI services.

### Networking Files

`networking/metallb/AddressPool.yaml` reserves LoadBalancer addresses `192.168.13.200-192.168.13.240`. Modify this to match the L2 subnet where services should be announced.

`networking/metallb/L2Advertisement.yaml` advertises the MetalLB pool on layer 2. Modify when changing pool names or advertisement scope.

`networking/metallb/values.yaml` enables MetalLB controller and speaker. Modify for MetalLB chart installation options.

`networking/multus/NetworkAttachmentDefinition-n2.yaml` defines the N2 macvlan network on `ens102` with `10.10.2.0/24`. AMF uses N2/SCTP toward RAN. Modify master interface, IPAM, VLAN, and namespace per cluster.

`networking/multus/NetworkAttachmentDefinition-n3.yaml` defines N3 on `ens103` with `10.10.3.0/24`. UPF uses N3/GTP-U toward gNB.

`networking/multus/NetworkAttachmentDefinition-n4.yaml` defines N4 on `ens104` with `10.10.4.0/24`. SMF and UPF use N4/PFCP.

`networking/multus/NetworkAttachmentDefinition-n6.yaml` defines N6 on `ens106` with `10.10.6.0/24`. UPF uses N6 toward the data network.

`networking/multus/NetworkAttachmentDefinition-n9.yaml` defines N9 on `ens109` with `10.10.9.0/24`. Use this for inter-UPF or intermediate UPF topologies.

`networking/sriov/SriovNetworkNodePolicy.yaml` defines SR-IOV VF creation using vendor `8086`, resource `sriov_netdevice`, and `numVfs: 8`. Modify for NIC vendor, PF selection, VF count, node selector, and device type.

`networking/sriov/SriovNetwork.yaml` exposes the SR-IOV resource into the `ts5g` namespace. Modify `networkNamespace`, `resourceName`, VLAN, and IPAM integration as required.

### Security Files

`security/network-policies/deny-all.yaml` denies all ingress and egress in namespace `ts5g`. Apply it only with explicit allow policies, or you will isolate the core.

`security/network-policies/allow-nf-communication.yaml` allows Pods labeled `app.kubernetes.io/part-of=ts5g` to communicate with each other and allows egress to namespaces. Modify labels and egress destinations for stricter production controls.

`security/network-policies/allow-external.yaml` allows external access to N2 SCTP 38412, N3 UDP 2152, and N4 UDP 8805. Restrict `0.0.0.0/0` to RAN, SMF, and UPF CIDRs in production.

`security/network-policies/allow-ingress.yaml` allows WebUI ingress to TCP 8080 from namespaces. Modify for your ingress-controller namespace or admin CIDRs.

`security/pss/pod-security-standards.yaml` labels the namespace for baseline enforcement and restricted audit/warn. Modify namespace and enforcement level per cluster policy.

`security/rbac/serviceaccount.yaml`, `role.yaml`, and `rolebinding.yaml` define a shared `ts5g-nf` identity and read permissions. The charts also create per-component RBAC. Modify only if your platform standardizes on shared identities.

`security/tls/cert-issuer.yaml` defines a cert-manager self-signed Issuer. Replace with a CAIssuer, ClusterIssuer, or enterprise PKI integration for production.

`security/tls/certificates.yaml` requests the `ts5g-sbi-tls` Secret for `*.ts5g.svc.cluster.local`. Modify DNS names and issuerRef per namespace and domain.

### Observability Files

`observability/prometheus/prometheus.yaml` creates a Prometheus instance selecting ServiceMonitors. Modify namespace, retention, storage, and selectors for your monitoring stack.

`observability/prometheus/servicemonitor.yaml` scrapes TS5G Services labeled `app.kubernetes.io/part-of=ts5g` in namespace `ts5g`. Modify namespaceSelector for scenario namespaces.

`observability/prometheus/rules.yaml` includes a basic `TS5GPodDown` alert. Extend it with NF registration, PFCP, GTP-U, MongoDB, latency, and error-rate alerts.

`observability/prometheus/values.yaml` contains kube-prometheus-stack values. Modify when installing or integrating Prometheus.

`observability/grafana/datasources.yaml`, `values.yaml`, and dashboard JSON files configure Grafana data source, admin password, sidecar dashboard loading, and TS5G dashboards. Change the admin password before production.

`observability/loki/*`, `observability/promtail/*`, `observability/tempo/*`, and `observability/opentelemetry/*` provide logs and traces examples. Modify endpoint URLs, retention, storage, receivers, exporters, and tenant settings for the target observability platform.

### GitOps, CI/CD, Scripts, And Docs

`gitops/argocd/ApplicationSet-monolithic.yaml` deploys the monolithic chart from a Git repo into namespace `ts5g`. Modify `repoURL`, `targetRevision`, valueFiles, destination cluster, namespace, and sync policy.

`gitops/argocd/ApplicationSet-upf-sites.yaml` generates UPF site applications for site-a, site-b, and site-c. Modify the generator list when adding sites.

`gitops/argocd/ApplicationSet-smf-upf-sites.yaml` generates distributed SMF+UPF site applications. Modify site list, repo URL, and target namespaces.

`gitops/fluxcd/HelmRepository-ts5g.yaml` points Flux to an OCI chart repository. Modify URL and credentials references for your chart registry.

`gitops/fluxcd/HelmRelease-monolithic.yaml` defines a Flux HelmRelease for TS5G using values from `ts5g-values`. Modify chart source, interval, release name, target namespace, valuesFrom, remediation, and rollback settings.

`gitops/fluxcd/Kustomization.yaml` tells Flux to reconcile the repo path. Modify path, sourceRef, interval, and prune behavior.

`gitops/fluxcd/values.yaml` is a small values example. Replace it with a complete ConfigMap source or environment values reference.

`cicd/Jenkinsfile` runs lint, validate, security scan, helm template, helm test, deploy, and rollback on failure. Modify agents, credentials, registry steps, chart packaging, and deployment gates.

`cicd/github-actions.yml` defines an equivalent GitHub Actions pipeline. Modify runners, tool installation, registry login, and protected branch deployment.

`cicd/gitlab-ci.yml` defines GitLab stages for lint through rollback. Modify images, variables, environments, approvals, and Kubernetes credentials.

`scripts/deploy-monolithic.sh` builds dependencies and deploys release `ts5g` to namespace `ts5g` with monolithic values.

`scripts/deploy-central-core.sh` deploys release `ts5g-core` from `charts/ts5g-core` to namespace `ts5g-core` with central-core values.

`scripts/deploy-upf-site.sh` deploys standalone UPF releases from `charts/upf` using `SITE=site-a` by default.

`scripts/deploy-smf-upf-site.sh` deploys regional SMF+UPF releases from `charts/smf-upf-pair` using `SITE=site-a` by default.

`scripts/validate.sh` runs Helm lint and renders monolithic manifests to `/tmp/ts5g-rendered.yaml`.

`scripts/health-check.sh` lists TS5G Pods and Services across namespaces.

`scripts/rollback.sh` rolls back release `ts5g` in namespace `ts5g`. Adapt it for non-monolithic releases.

`scripts/cleanup.sh` uninstalls monolithic release `ts5g`. Use carefully in non-lab environments.

The `docs/*.md` files are topic notes for install, architecture, upgrade, backup/restore, troubleshooting, security, operations, and networking. Keep them aligned with this handbook when procedures change.

## Section 5: Monolithic Deployment

### Architecture

In the monolithic model, one Kubernetes cluster hosts MongoDB, all control-plane NFs, UPF, and WebUI. It is the simplest topology for a first deployment because every Service resolves through in-cluster DNS and every NF can reach NRF by the release-local service name. It is appropriate for labs, integration environments, compact edge deployments, and production only when capacity, latency, regulatory, and failure-domain requirements allow one cluster to host both control and user plane.

```text
RAN/gNB --N2/SCTP--> AMF
RAN/gNB --N3/GTP-U-> UPF --N6--> Data Network
AMF/SMF/UDM/AUSF/NSSF/PCF/CHF/NEF/WebUI --SBI--> NRF
SMF --N4/PFCP--> UPF
NFs --MongoDB driver/API--> MongoDB StatefulSet
```

### Files Used

Use `charts/ts5g` with `environments/monolithic/values.yaml`. Optional prerequisites are `networking/multus/*` for data-plane interfaces, `networking/metallb/*` for LoadBalancer IPs, `security/*` for namespace policy, and `observability/*` for monitoring.

### Required Configuration

Before deploying, change `global.namespace` if your namespace is not `ts5g-monolithic`, set `global.imageRegistry` and every image registry if your private registry differs, set `global.imageTag` and child image tags to the tested build, set MongoDB persistence size and storage class, confirm AMF N2 exposure, confirm SMF can reach UPF N4, configure UPF N3 and N6 interfaces, and set real secrets or `externalSecretName`. If you use Multus, create the NetworkAttachmentDefinitions first and set `multus.enabled: true` plus networks on AMF, SMF, and UPF as appropriate.

Example UPF network override:

```yaml
upf:
  multus:
    enabled: true
    networks:
      - ts5g-n3
      - ts5g-n4
      - ts5g-n6
  sriov:
    enabled: false
  config:
    data:
      nrf:
        uri: http://ts5g-nrf:8081
      dnn: internet
      ipPools:
        - cidr: 10.60.0.0/16
```

### Deployment Commands

```bash
cd ts5g-helm
kubectl create namespace ts5g --dry-run=client -o yaml | kubectl apply -f -
helm dependency build charts/ts5g
helm lint charts/ts5g
helm template ts5g charts/ts5g -f environments/monolithic/values.yaml >/tmp/ts5g-monolithic.yaml
helm upgrade --install ts5g charts/ts5g -n ts5g --create-namespace -f environments/monolithic/values.yaml --wait --timeout 15m
```

Expected result: Helm reports release `ts5g` deployed or upgraded, Pods move from Pending or Init to Running, Services exist for enabled NFs, and HPAs/PDBs/ServiceMonitors exist when enabled.

### Verification

```bash
helm status ts5g -n ts5g
kubectl get pods -n ts5g -l app.kubernetes.io/part-of=ts5g -o wide
kubectl get svc -n ts5g -l app.kubernetes.io/part-of=ts5g
kubectl get hpa,pdb,servicemonitor -n ts5g
kubectl logs -n ts5g deploy/ts5g-nrf --tail=100
kubectl logs -n ts5g deploy/ts5g-amf --tail=100
kubectl logs -n ts5g deploy/ts5g-smf --tail=100
kubectl logs -n ts5g deploy/ts5g-upf --tail=100
```

Check NRF registration in NRF logs or through any NRF management endpoint your TS5G build exposes. Then validate N2 from RAN to AMF on SCTP 38412, N4 from SMF to UPF on UDP 8805, N3 from RAN to UPF on UDP 2152, and N6 routing from UPF to the data network. Kubernetes Ready only tells you probes passed; telecom validation requires those interfaces.

### Rollback, Scaling, Upgrade

Rollback with `helm history ts5g -n ts5g` and `helm rollback ts5g <revision> -n ts5g --wait`. Scale by changing `replicaCount` when autoscaling is disabled or `autoscaling.minReplicas` and `maxReplicas` when enabled. Upgrade by changing values, rendering, linting, and running `helm upgrade --install`. For image upgrades, change both global and component-specific tags if component sections override the global value.

### Monolithic Troubleshooting

If Pods are Pending, inspect node capacity, PVC binding, node selectors, tolerations, and Multus/SR-IOV resources. If initContainers wait forever, a dependency Service name or port is wrong. If AMF does not register to NRF, check NRF URI, DNS, NetworkPolicy, TLS mode, and NRF readiness. If SMF cannot connect to UPF, check N4 IP route, UDP 8805, UPF service/Pod IP, NetworkPolicy, and UPF logs. If data traffic fails while PFCP works, troubleshoot N3/N6, routes, NAT, MTU, and firewall rules.

## Section 6: Distributed UPF Deployment

### Architecture

In distributed UPF mode, the central cluster runs the control plane and SMF, while one or more remote clusters or remote namespaces run only UPF. This keeps session control centralized but places user-plane forwarding close to RAN and data networks. The key operational challenge is N4/PFCP routing between central SMF and remote UPF plus N3/N6 routing at each site.

```text
Central cluster: MongoDB, NRF, UDR, UDM, AUSF, NSSF, PCF, CHF, NEF, AMF, SMF, N3IWF, WebUI
Remote site A: UPF only
Remote site B: UPF only
Remote site C: UPF only
SMF --N4/PFCP routed network--> each remote UPF
RAN --N3/GTP-U--> local UPF --N6--> local data network
```

### Files To Modify

Use `environments/central-core/values.yaml` for central core and `environments/upf-sites/values-upf-site-a.yaml` per UPF site. In central core, `upf.enabled` is false. In UPF site values, most control-plane NFs are false and `upf.enabled` is true. Modify `networking/multus` and `networking/sriov` per cluster.

For each UPF site, change N4 IP, N3 IP, N6 IP, DNN, IP pool, route to central SMF, optional route to central NRF, node placement, and performance settings. A complete site override should look like this conceptually:

```yaml
global:
  namespace: ts5g-upf-site-a
  topology: upf-site-a
upf:
  enabled: true
  replicaCount: 1
  config:
    data:
      nrf:
        uri: http://central-nrf.example.net:8081
      smf:
        pfcpAddress: 10.10.4.10
      interfaces:
        n3:
          address: 10.10.3.21
        n4:
          address: 10.10.4.21
        n6:
          address: 10.10.6.21
      dnn: internet
      ipPools:
        - cidr: 10.61.0.0/16
  multus:
    enabled: true
    networks: [ts5g-n3, ts5g-n4, ts5g-n6]
  nodeSelector:
    node-role.kubernetes.io/upf: "true"
```

### Deployment Sequence

First deploy central core. Then verify NRF, AMF, SMF, and MongoDB. Then apply remote site networking prerequisites. Then deploy each UPF site. Finally configure SMF policy/user-plane selection so it knows the remote UPF address, DNN, slice, and pool.

```bash
cd ts5g-helm
./scripts/deploy-central-core.sh
SITE=site-a ./scripts/deploy-upf-site.sh
SITE=site-b ./scripts/deploy-upf-site.sh
SITE=site-c ./scripts/deploy-upf-site.sh
```

The generated script names are convenient, but verify the namespace convention before production. `deploy-upf-site.sh` deploys release `upf-a` into namespace `upf-site-a` when `SITE=site-a`, using `environments/upf-sites/values-upf-site-a.yaml`.

### Validation

Validate central services, then each site. From the central cluster, confirm reachability to remote UPF N4. From remote site, confirm reachability to central SMF and optionally NRF. Check that UPF logs show PFCP association, that SMF logs show the UPF as available, and that user traffic uses the site-specific IP pool.

Common mistakes: forgetting UDP firewall rules for N4, using Pod IPs that change instead of stable routed addresses, enabling UPF in central values by accident, leaving default DNN or pool duplicated across sites, applying NetworkAttachmentDefinitions in namespace `ts5g` while the release namespace is `ts5g-upf-site-a`, and applying a deny-all policy without site-specific allows.

## Section 7: Distributed SMF + UPF Deployment

### Architecture

Distributed SMF+UPF places session management and user plane at the regional or site layer. Central core still hosts shared database, NRF, UDR, UDM, AUSF, NSSF, PCF, CHF, NEF, AMF, N3IWF, and WebUI. Each site runs its own SMF and UPF. This reduces N4 latency, gives each region operational autonomy for user-plane sessions, and allows DNN or slice assignment per region.

```text
Central core: NRF and shared control functions
Site A: SMF + UPF for DNN/slice A
Site B: SMF + UPF for DNN/slice B
AMF/NRF route session selection to the correct site SMF
Site SMF --local N4--> Site UPF
Site UPF --N3/N6--> RAN and data network
```

### Configuration Changes

Modify `environments/smf-upf-sites/values-site-a.yaml` per site and install it with `charts/smf-upf-pair`. In these files `smf.enabled` and `upf.enabled` are true, and no other NFs are part of the chart. Set the SMF NRF URI to the central NRF address, set SMF DNN and slice rules, set UPF local N4 address, configure UPF N3/N6, enable Multus/SR-IOV if needed, and avoid overlapping UE IP pools.

Example regional values fragment:

```yaml
global:
  namespace: ts5g-smf-upf-site-a
  topology: smf-upf-site-a
smf:
  enabled: true
  config:
    data:
      nrf:
        uri: http://central-nrf.example.net:8081
      userPlane:
        upfs:
          - name: site-a-upf
            n4Address: 10.10.4.31
            dnn: internet
            slices:
              - sst: 1
                sd: "010203"
upf:
  enabled: true
  config:
    data:
      interfaces:
        n3:
          address: 10.10.3.31
        n4:
          address: 10.10.4.31
        n6:
          address: 10.10.6.31
      ipPools:
        - cidr: 10.71.0.0/16
  multus:
    enabled: true
    networks: [ts5g-n3, ts5g-n4, ts5g-n6]
```

### Deployment Sequence

Deploy central core first with `environments/central-core/values-no-smf.yaml` layered on top so SMF does not run centrally, then expose NRF/SBI endpoints to sites. Apply site networking. Deploy site A, then site B, then site C. Register each site SMF with central NRF, verify NRF discovery, then validate local PFCP association between SMF and UPF. Finally test UE attach/session establishment for the DNN and slice mapped to that site.

```bash
cd ts5g-helm
./scripts/deploy-central-core.sh
SITE=site-a ./scripts/deploy-smf-upf-site.sh
SITE=site-b ./scripts/deploy-smf-upf-site.sh
SITE=site-c ./scripts/deploy-smf-upf-site.sh
```

Troubleshooting differs from UPF-only mode: if a session does not select the site, check AMF/NSSF/NRF/SMF discovery, slice mapping, and DNN policy. If PFCP fails, troubleshoot local N4. If traffic fails after session creation, troubleshoot UPF N3/N6 and IP pool routing.

## Section 8: Configuration Change Matrix

| Parameter | Monolithic | Distributed UPF | Distributed SMF+UPF |
|---|---|---|---|
| Main values file | `environments/monolithic/values.yaml` | `central-core/values.yaml` plus `upf-sites/values-upf-site-*.yaml` | `central-core/values.yaml` plus `smf-upf-sites/values-site-*.yaml` |
| Namespace | One namespace such as `ts5g` | Central namespace plus one namespace per UPF site | Central namespace plus one namespace per SMF+UPF site |
| NRF address | In-cluster Service such as `http://ts5g-nrf:8081` | Central NRF for central NFs; remote UPF may need routed central NRF if it registers | Central NRF must be reachable from each site SMF |
| SMF address | In-cluster Service | Central SMF must be reachable from remote UPF over N4 | Site-local SMF is reachable by site UPF; central NRF discovers it |
| UPF address | Local in-cluster or Multus address | Remote site N4/N3/N6 addresses are mandatory | Site-local UPF N4/N3/N6 addresses are mandatory |
| N3 interface | Usually local UPF interface | Per remote UPF site | Per SMF+UPF site |
| N4 interface | SMF to local UPF | Central SMF to remote UPF routed network | Site SMF to site UPF local network |
| N6 interface | Local data network | Site data network | Site data network |
| DNN | Global or local default | Must be unique or intentionally shared per site | Mapped per regional SMF and UPF |
| IP pools | One or more pools in monolithic UPF | Unique per UPF site to avoid route conflicts | Unique per site or slice |
| Multus | Optional; recommended for N2/N3/N4/N6 realism | Usually required at UPF sites | Usually required at sites |
| SR-IOV | Optional for high throughput | Common for remote UPF | Common for site UPF |
| MongoDB | Enabled locally | Enabled in central core only | Enabled in central core only |
| WebUI | Enabled locally | Enabled central only | Enabled central only |
| Operational risk | Simpler DNS, fewer routed links | N4 routing and site isolation | Service discovery, slice mapping, and site routing |

The most important difference is where N4 lives. In monolithic mode N4 is inside the cluster. In distributed UPF mode N4 crosses from central SMF to remote UPF. In distributed SMF+UPF mode N4 becomes local to the site, but SBI discovery from site SMF to central NRF becomes critical.

## Section 9: CI/CD Deployment Guide

The desired CI/CD flow is: Developer -> GitLab or GitHub -> Jenkins or native CI runner -> Docker build -> image push -> Helm validation/package -> Helm upgrade -> Kubernetes verification. The checked-in pipelines focus on Helm linting, rendering, scanning, testing, deployment, and rollback. A production pipeline should add image build and promotion stages before Helm upgrade.

### Stage 1: Checkout

Purpose: fetch the exact Git revision that contains Dockerfiles, Helm charts, environment values, and scripts. Files used: all repository files, especially `charts/`, `environments/`, `scripts/`, and `cicd/`. Commands: `git checkout`, CI checkout action, or Jenkins SCM checkout. Output: immutable workspace.

### Stage 2: Unit Test

Purpose: validate application code before packaging images. This generated Helm repo does not include TS5G source code tests, so integrate the TS5G application repo test commands here. Files used: service source repos, test configs, and any chart unit tests if added. Commands might be `go test ./...`, `pytest`, or component-specific tests. Output: pass/fail signal before building images.

### Stage 3: Docker Build

Purpose: build NF images for AMF, SMF, UPF, NRF, and other components. Files used: Dockerfiles and source code from TS5G component repositories. Commands: `docker build -t 192.168.13.141:5000/ts5g/amf:20250917 .` per component. Output: versioned immutable images.

### Stage 4: Image Push

Purpose: push images to the registry consumed by Kubernetes. Files used: CI registry credentials and image naming convention. Commands: `docker login`, `docker push`. Output: images available to cluster nodes. The values files must reference the same registry and tag.

### Stage 5: Helm Packaging

Purpose: prepare chart dependencies and optionally publish an OCI chart. Files used: `charts/ts5g/Chart.yaml`, all child charts, and environment values. Commands: `helm dependency build charts/ts5g`, `helm lint charts/ts5g`, `helm package charts/ts5g`, and optionally `helm push`. Output: chart artifact and rendered validation.

### Stage 6: Helm Upgrade

Purpose: deploy the new desired state. Files used: selected environment values and scripts. Commands: `helm upgrade --install ts5g charts/ts5g -n ts5g --create-namespace -f environments/monolithic/values.yaml --wait --timeout 15m`. For central/site deployments, use the matching scripts or explicit commands. Output: new Helm release revision.

### Stage 7: Verification

Purpose: prove the release works. Files used: `scripts/health-check.sh`, observability dashboards, logs, and test UE/RAN tools. Commands: `helm status`, `kubectl get pods`, `kubectl logs`, `helm test`, NF registration checks, PFCP checks, and traffic tests. Output: deployment accepted or rolled back.

The included Jenkinsfile runs `helm lint`, a permissive `kubectl kustomize . || true`, `trivy fs .`, `helm template`, `helm test`, deploy, and rollback on failure. GitHub Actions and GitLab CI mirror the same intent. For production, add environment approvals, chart diff, registry login, kubeconfig injection through secrets, `--atomic` Helm upgrades where appropriate, and rollback that targets the actual release and namespace.

## Section 10: GitOps

GitOps means Git is the desired state and a controller reconciles Kubernetes to match it. Operators change values files and manifests through pull requests. ArgoCD or Flux detects the change, renders Helm, applies manifests, reports health, and can self-heal drift.

ArgoCD files live in `gitops/argocd`. `ApplicationSet-monolithic.yaml` creates one monolithic application. `ApplicationSet-upf-sites.yaml` creates one application per UPF site from a list generator. `ApplicationSet-smf-upf-sites.yaml` creates one application per SMF+UPF site. Before use, change `repoURL: https://git.example.com/platform/ts5g-helm.git` to your repo, set the correct branch or tag in `targetRevision`, confirm `path: charts/ts5g`, and confirm `helm.valueFiles` paths.

Flux files live in `gitops/fluxcd`. `HelmRepository-ts5g.yaml` points at an OCI chart repository. `HelmRelease-monolithic.yaml` reconciles a Helm release and gets values from a ConfigMap named `ts5g-values`. `Kustomization.yaml` tells Flux to reconcile a repo path. Before use, define the GitRepository source, configure authentication, create the values ConfigMap, and add remediation policy.

Rollback in GitOps is usually a Git revert. You revert the commit that changed image tags or values, merge it, and let the controller sync the previous desired state. ArgoCD can also roll back to a previous application history entry, and Flux HelmRelease can remediate failed upgrades, but Git history should remain the source of truth. Synchronization means the controller periodically compares live cluster state to Git-rendered state; drift from manual `kubectl edit` is overwritten when self-heal is enabled.

## Section 11: Day-2 Operations

### Adding A New UPF

Copy an existing `environments/upf-sites/values-upf-site-a.yaml` to a new site file, change namespace/topology, set unique N3/N4/N6 addresses, set a non-overlapping UE IP pool, configure DNN and slice, add Multus/SR-IOV resources for the site namespace, update ArgoCD ApplicationSet generator or CI deployment list, and update central SMF user-plane configuration to select the new UPF. Deploy with `SITE=site-d ./scripts/deploy-upf-site.sh` after adapting the script naming or run explicit Helm command.

### Adding A New DNN

Add the DNN to SMF policy/session configuration, map it to the correct UPF or UPF group, assign a UE IP pool, add N6 routing and firewall policy, update PCF policy if used, and test with a UE profile that requests the DNN. Avoid reusing pools across sites unless route aggregation is intentionally designed.

### Scaling AMF, SMF, And UPF

For AMF and SMF, increase `autoscaling.minReplicas` and `maxReplicas` or disable autoscaling and set `replicaCount`. Ensure PDB `minAvailable` still allows node maintenance. For UPF, scaling is more sensitive because data-plane state, PFCP association, SR-IOV devices, and N3/N6 routing may not be horizontally stateless. Prefer adding UPF instances with explicit selection policy over blindly increasing replicas unless the TS5G UPF supports that mode.

### Changing Image Version

Change `global.imageTag` and any component-specific `image.tag` overrides. Render with `helm template`, deploy in staging, check probes and NF registration, then promote. Use immutable tags in production where possible; if `20250917` is reused for different image contents, rollback becomes unreliable.

### Changing MongoDB

MongoDB is a StatefulSet with persistence. Before changing image, replica count, storage, or auth settings, take a backup. Confirm PVC expansion support if increasing size. Do not reduce volume size in-place. For major version changes, follow MongoDB upgrade order and compatibility rules outside this generated chart.

### Backup, Restore, Disaster Recovery

Back up MongoDB data, Helm values, Secrets, TLS material, Git repo state, and cluster networking definitions. A practical backup runbook includes `mongodump` or storage snapshots, `helm get values`, `helm get manifest`, sealed/external secret backup, and exported NetworkAttachmentDefinitions/SR-IOV policies. Restore by rebuilding namespace/security/networking prerequisites, restoring MongoDB, applying the same chart version and values, then verifying NRF registration and PDU sessions. For disaster recovery, document which site becomes active, how DNS or routed IPs move, and how UE IP pools avoid conflict.

## Section 12: Troubleshooting

Use a layered flow: Helm release -> Kubernetes objects -> Pod lifecycle -> config and secrets -> Service/DNS -> NetworkPolicy -> Multus/SR-IOV -> NF protocol -> end-to-end traffic. Do not jump directly to application logs before confirming the resource exists and the Pod has the expected config.

### AMF Not Registering To NRF

```text
AMF Pod Running?
  no -> describe Pod, fix image/config/probes/resources
  yes -> can AMF resolve NRF Service?
    no -> check Service name, namespace, CoreDNS
    yes -> can AMF reach NRF port?
      no -> check NetworkPolicy, Service endpoints, TLS, port
      yes -> check AMF config nrf.uri, NRF logs, certs, NF profile
```

Commands: `kubectl describe pod`, `kubectl exec` with DNS tools where allowed, `kubectl get endpoints`, AMF logs, NRF logs, and rendered ConfigMap inspection.

### SMF Not Connecting To UPF

```text
SMF and UPF Pods Ready?
  no -> fix Pod lifecycle first
  yes -> is N4 address correct?
    no -> edit SMF/UPF values
    yes -> is UDP 8805 routed and allowed?
      no -> fix firewall, NetworkPolicy, Multus route
      yes -> inspect PFCP association logs and UPF config
```

For distributed UPF, test from central SMF node/network to remote UPF N4. For SMF+UPF sites, test site-local N4 first.

### UPF PFCP Failure

PFCP failures usually mean wrong N4 IP, wrong bind interface, missing route, firewall blocked UDP 8805, NetworkPolicy blocked traffic, UPF not listening, or SMF configured for a different node ID. Check UPF logs, SMF logs, `kubectl get svc`, Pod IPs, Multus-assigned IPs, and node-level routes.

### MongoDB Failure

If MongoDB Pods are Pending, inspect PVCs and storage class. If CrashLoopBackOff, inspect logs and permissions. If NFs cannot connect, verify MongoDB Service DNS, port 27017, Secret values, NetworkPolicy, and database URL in each ConfigMap. For data issues, restore from backup in a staging namespace before touching production.

### Pod CrashLoopBackOff

Run `kubectl describe pod`, inspect last state, events, and logs with `--previous`. Common causes are invalid generated config, missing Secret, read-only filesystem conflict, app cannot bind privileged/telecom port, dependency unavailable, or command/args mismatch. Render the ConfigMap with `helm template` and compare it to the expected TS5G config.

### ImagePullBackOff

Check image registry, repository, tag, pull secret, node DNS, registry TLS, and network egress. The repo defaults to `192.168.13.141:5000/ts5g/*:20250917`; every cluster node must be able to pull that registry.

### Helm Upgrade Failed

Run `helm status`, `helm history`, and `kubectl get events`. If the release is stuck due to hooks or waiting dependencies, inspect hook annotations and initContainers. If templates fail, run `helm template --debug`. If Kubernetes rejects resources, check API versions and CRDs such as ServiceMonitor, cert-manager, Multus, or SR-IOV. Roll back with `helm rollback` after capturing failure logs.

### NetworkPolicy Issue

Temporarily list all policies in the namespace. Confirm selectors match the actual labels. Remember that once a Pod is selected by an ingress or egress policy, only allowed traffic passes. For telecom protocols, allow SCTP 38412, UDP 2152, UDP 8805, TCP SBI ports, MongoDB TCP 27017, metrics, and DNS as needed.

### Multus Issue

Check that the NetworkAttachmentDefinition exists in the same namespace as the Pod or is referenced with namespace/name syntax. Confirm the master interface exists on the node, Whereabouts or IPAM is installed, the IP range is free, and Pod annotations were rendered. Pod events usually show CNI errors clearly.

### SR-IOV Issue

Check SR-IOV operator health, NodePolicy status, node labels, VF creation, advertised resources, and Pod resource requests. If the UPF requests a resource name not advertised by the node, the Pod stays Pending. Align `sriov.resourceName`, SriovNetwork `resourceName`, and node allocatable resources.

## Production Best Practices

Keep values in Git, use immutable image tags, deploy through CI/CD or GitOps, separate central and site namespaces, restrict NetworkPolicies by CIDR and labels, use external secret management, replace self-signed TLS for production SBI, test rollback before the first production change, reserve non-overlapping UE pools, document every N2/N3/N4/N6/N9 subnet, and keep a site matrix with DNN, slice, UPF address, SMF address, pool, and owner.

For every change, answer five questions before deploying: which release and namespace changes, which values file changes, which NF protocol path is affected, how will it be verified, and how will it be rolled back. That tiny discipline prevents most painful Helm-based telecom incidents.

## Appendix A: Complete File Inventory

The following inventory is generated from the repository and should be reviewed when files are added or removed.

- `.gitignore`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `Makefile`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/amf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ausf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/chf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/mongodb/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/n3iwf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nef/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nrf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/nssf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/pcf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/smf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ts5g/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ts5g/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ts5g/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/ts5g/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udm/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/udr/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/upf/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/Chart.yaml`: chart metadata, version, app version, and dependency metadata where applicable. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/README.md`: top-level repository support file. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/NOTES.txt`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/_helpers.tpl`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/configmap.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/deployment.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/hpa.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/networkpolicy.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/pdb.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/role.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/rolebinding.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/secret.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/service.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/serviceaccount.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/templates/servicemonitor.yaml`: Helm template that renders Kubernetes resources or release notes. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `charts/webui/values.yaml`: default runtime configuration and values interface for the chart. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `cicd/Jenkinsfile`: CI/CD pipeline definition or pipeline documentation. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `cicd/README.md`: CI/CD pipeline definition or pipeline documentation. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `cicd/github-actions.yml`: CI/CD pipeline definition or pipeline documentation. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `cicd/gitlab-ci.yml`: CI/CD pipeline definition or pipeline documentation. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `docs/ARCHITECTURE.md`: supporting documentation topic note. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `docs/BACKUP-RESTORE.md`: supporting documentation topic note. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `docs/INSTALL.md`: supporting documentation topic note. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `docs/NETWORKING.md`: supporting documentation topic note. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `docs/OPERATIONS.md`: supporting documentation topic note. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `docs/SECURITY.md`: supporting documentation topic note. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `docs/TROUBLESHOOTING.md`: supporting documentation topic note. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `docs/UPGRADE.md`: supporting documentation topic note. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `environments/central-core/values.yaml`: scenario-specific values file selected during deployment. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `environments/monolithic/values.yaml`: scenario-specific values file selected during deployment. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `environments/smf-upf-sites/values-site-a.yaml`: scenario-specific values file selected during deployment. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `environments/smf-upf-sites/values-site-b.yaml`: scenario-specific values file selected during deployment. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `environments/smf-upf-sites/values-site-c.yaml`: scenario-specific values file selected during deployment. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `environments/upf-sites/values-upf-site-a.yaml`: scenario-specific values file selected during deployment. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `environments/upf-sites/values-upf-site-b.yaml`: scenario-specific values file selected during deployment. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `environments/upf-sites/values-upf-site-c.yaml`: scenario-specific values file selected during deployment. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/argocd/ApplicationSet-monolithic.yaml`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/argocd/ApplicationSet-smf-upf-sites.yaml`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/argocd/ApplicationSet-upf-sites.yaml`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/argocd/README.md`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/fluxcd/HelmRelease-monolithic.yaml`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/fluxcd/HelmRepository-ts5g.yaml`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/fluxcd/Kustomization.yaml`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/fluxcd/README.md`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `gitops/fluxcd/values.yaml`: GitOps controller manifest for ArgoCD or FluxCD. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/metallb/AddressPool.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/metallb/L2Advertisement.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/metallb/README.md`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/metallb/values.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/multus/NetworkAttachmentDefinition-n2.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/multus/NetworkAttachmentDefinition-n3.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/multus/NetworkAttachmentDefinition-n4.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/multus/NetworkAttachmentDefinition-n6.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/multus/NetworkAttachmentDefinition-n9.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/multus/README.md`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/sriov/README.md`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/sriov/SriovNetwork.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `networking/sriov/SriovNetworkNodePolicy.yaml`: cluster networking prerequisite or network add-on configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/grafana/README.md`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/grafana/dashboards/alerts.json`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/grafana/dashboards/network-traffic.json`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/grafana/dashboards/nf-performance.json`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/grafana/dashboards/ts5g-overview.json`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/grafana/datasources.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/grafana/values.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/loki/README.md`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/loki/loki-config.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/loki/values.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/opentelemetry/README.md`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/opentelemetry/otel-collector-config.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/opentelemetry/values.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/prometheus/README.md`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/prometheus/prometheus.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/prometheus/rules.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/prometheus/servicemonitor.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/prometheus/values.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/promtail/README.md`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/promtail/promtail-config.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/promtail/values.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/tempo/README.md`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/tempo/tempo-config.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `observability/tempo/values.yaml`: monitoring, logging, dashboard, or tracing configuration. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/README.md`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/cleanup.sh`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/deploy-central-core.sh`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/deploy-monolithic.sh`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/deploy-smf-upf-site.sh`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/deploy-upf-site.sh`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/health-check.sh`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/rollback.sh`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `scripts/validate.sh`: operator convenience script for validation, deployment, rollback, cleanup, or health checks. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/network-policies/README.md`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/network-policies/allow-external.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/network-policies/allow-ingress.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/network-policies/allow-nf-communication.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/network-policies/deny-all.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/pss/README.md`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/pss/pod-security-standards.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/rbac/README.md`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/rbac/role.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/rbac/rolebinding.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/rbac/serviceaccount.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/tls/README.md`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/tls/cert-issuer.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.
- `security/tls/certificates.yaml`: security control for policy, RBAC, TLS, or pod security. Modify when its owning operational concern changes; validate with `helm lint`, `helm template`, YAML parsing, or the matching controller before production.

## Appendix B: Pre-Production Checklist

- Cluster nodes sized for MongoDB, control-plane NFs, and UPF throughput.
- StorageClass selected and MongoDB PVC capacity validated.
- Registry reachable from every node; pull secrets configured if required.
- Namespaces, Pod Security labels, RBAC, and NetworkPolicies reviewed.
- Multus NetworkAttachmentDefinitions adjusted for real NIC names, VLANs, and IP ranges.
- SR-IOV NodePolicy tested on UPF nodes if using hardware acceleration.
- NRF, SMF, AMF, UPF, DNN, slice, and UE pool values reviewed by telecom owner.
- CI/CD renders manifests and blocks unsafe changes.
- Observability dashboards, alerts, and log collection enabled.
- Backup and rollback procedures tested in staging.
- Site matrix updated for every deployed UPF and SMF+UPF site.

## Appendix C: Daily Operations Command Set

```bash
cd ts5g-helm
helm list -A | grep ts5g
helm history ts5g -n ts5g
helm get values ts5g -n ts5g
helm get manifest ts5g -n ts5g >/tmp/ts5g-live.yaml
helm template ts5g charts/ts5g -f environments/monolithic/values.yaml >/tmp/ts5g-rendered.yaml
kubectl get pods -A -l app.kubernetes.io/part-of=ts5g -o wide
kubectl get svc,endpoints -A -l app.kubernetes.io/part-of=ts5g
kubectl get events -A --sort-by=.lastTimestamp | tail -50
kubectl logs -n ts5g deploy/ts5g-nrf --tail=200
kubectl logs -n ts5g deploy/ts5g-amf --tail=200
kubectl logs -n ts5g deploy/ts5g-smf --tail=200
kubectl logs -n ts5g deploy/ts5g-upf --tail=200
```

Use these commands as a first response during incidents. They quickly answer whether Helm, Kubernetes, Services, endpoints, and NF logs agree about the state of the system.
