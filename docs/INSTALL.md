# Install

Install monolithic: `helm dependency build charts/ts5g && helm upgrade --install ts5g charts/ts5g -n ts5g --create-namespace -f environments/monolithic/values.yaml`.

If MongoDB is `Pending` because the cluster has no default StorageClass, use the
default monolithic values in this repository. They run MongoDB as a single
ephemeral lab instance. If a failed release already created a persistent
StatefulSet, clean it up before reinstalling:

```bash
helm uninstall ts5g -n ts5g || true
kubectl delete pvc -n ts5g -l app.kubernetes.io/component=mongodb --ignore-not-found
helm upgrade --install ts5g charts/ts5g -n ts5g --create-namespace -f environments/monolithic/values.yaml
```

For production storage, add `-f environments/monolithic/values-production-storage.yaml`
and set `mongodb.persistence.storageClassName` to the cluster StorageClass.
