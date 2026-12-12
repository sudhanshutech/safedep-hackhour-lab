# Production setup

The files a real team would commit to protect builds and running pods with pmg. Nothing here fails on purpose; the demos live in `docker/demo/`, `k8s/` and the `demo-*` workflows.

## How it fits together

1. `docker/base.Dockerfile` is the company base image: Node 22 slim, CA certificates, and pmg installed for every user. Every `npm` / `pip` in an image built `FROM` it goes through pmg.
2. `docker/app.Dockerfile` builds the app `FROM` that base. Its `npm ci` is checked during the build, and anything installed later in the running container is checked too.
3. `.github/workflows/release.yml` builds both images on every push to `master` that touches the app, smoke-tests them, and pushes them to GHCR. A blocked package stops the release before anything is pushed.
4. `deploy/k8s/` runs the app. A managed pmg config, mounted read-only from a ConfigMap, sets `global_lockdown: true`, so nothing in the pod (an AI agent included) can switch pmg off with an environment variable.

## Build locally

```bash
docker build -f docker/base.Dockerfile -t hackhour-node-base:22 .
docker build -f docker/app.Dockerfile --build-arg BASE_IMAGE=hackhour-node-base:22 \
  --secret id=safedep_api_key,env=SAFEDEP_API_KEY \
  --secret id=safedep_tenant_id,env=SAFEDEP_TENANT_ID \
  -t hackhour-node:local .
docker run --rm -p 3000:3000 hackhour-node:local      # curl localhost:3000/health
```

## Deploy to a local kind cluster

```bash
kind load docker-image hackhour-node:local --name pmg-lab
cd deploy/k8s/overlays/prod
kustomize edit set image hackhour-node=hackhour-node:local    # or: the GHCR tag from the release run
cd -

kubectl apply -f deploy/k8s/overlays/prod/namespace.yaml
kubectl -n payments-prod create secret generic safedep-cloud \
  --from-literal=SAFEDEP_API_KEY="$SAFEDEP_API_KEY" \
  --from-literal=SAFEDEP_TENANT_ID="$SAFEDEP_TENANT_ID"
kubectl apply -k deploy/k8s/overlays/prod
kubectl -n payments-prod rollout status deploy/hackhour-node
```

No `kustomize` binary? `kubectl kustomize` and `kubectl apply -k` are built in. To set the image without it, edit `newName` / `newTag` in `deploy/k8s/overlays/prod/kustomization.yaml`.

With a local image, also set `imagePullPolicy: IfNotPresent` (the default for any tag except `latest`, so a tag like `:local` already works).

## Check that pmg is locked on

```bash
POD=$(kubectl -n payments-prod get pod -l app.kubernetes.io/name=hackhour-node -o name | head -1)

kubectl -n payments-prod exec "$POD" -- pmg config path          # shows the managed config and lockdown
kubectl -n payments-prod exec "$POD" -- sh -c 'cd /tmp && npm init -y >/dev/null && npm install safedep-test-pkg@0.1.3'   # blocked

# Lockdown: the environment can't turn the guard off
kubectl -n payments-prod exec "$POD" -- sh -c 'cd /tmp && PMG_INSECURE_INSTALLATION=true npm install safedep-test-pkg@0.1.3'   # still blocked
```

The pod reports to SafeDep Cloud as `k8s:pmg-lab/payments-prod/hackhour-node`. Under lockdown pmg takes the endpoint id only from the managed config, so each overlay sets its own in `pmg-config.yml`.

## What to change for your own service

- Image names: `release.yml` pushes to `ghcr.io/<owner>/hackhour-node[-base]`, and the overlay points at that path.
- `endpoint_id` in `overlays/prod/pmg-config.yml`: `k8s:<cluster>/<namespace>/<workload>`.
- Credentials: in CI prefer OIDC (repo variable `SAFEDEP_TENANT_ID` plus a workload identity rule in SafeDep Cloud). In the cluster, sync `safedep-cloud` from your secret store rather than creating it by hand.
- Pin `PMG_VERSION` in `docker/base.Dockerfile` and bump it on purpose.
