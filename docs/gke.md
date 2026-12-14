# Bree on GKE

The same package as the appliance, on Google Kubernetes Engine, with Google's own
services behind the platform contract of [ADR 0029](https://github.com/breehq/bree/blob/main/docs/decisions/0029-installs.md):
Cloud SQL, Cloud Storage, Artifact Registry and Workload Identity, called through
their own APIs. Nothing here uses an S3 layer or a static cloud key, except where
[Not keyless yet](#not-keyless-yet) says so.

**Status: run twice on GKE, at small one-zone shapes.** On 2026-12-11 it ran from an empty project
(one zone, `e2-standard-4` system, `n2-standard-8` sandbox, `n2-standard-4` build): the module,
`up`, `check-metadata`, sign-up and the GitHub App, an environment build pushing to Artifact
Registry, a task in a gVisor sandbox with suspend and wake, webhooks through the load balancer,
`down` and `destroy`. A second install the same day, in another new project with 6 sandbox and 2 build
vCPUs, got as far as answering a question from Slack. Both installs needed a second apply. Not run yet: the
default two-zone shape, HA Cloud SQL, `up` again after `down`, `up` running OpenTofu itself, the assets bucket
for microVMs, and node upgrades. Both installs ran before the registry account was split and before the state
check existed. Neither change has run on a live cluster yet.

## What it builds

`modules/gcp` (OpenTofu) creates, in one project:

| Platform contract | On Google Cloud |
|---|---|
| Kubernetes 1.37+ with privileged pods, cgroup v2 and NetworkPolicy | GKE **Standard** (Autopilot refuses what Substrate's workers need), release channel Regular, Workload Identity, Dataplane V2, private nodes behind Cloud NAT, control plane reached through its DNS endpoint only |
| Nodes for services, workers and builds | Three pools: `system` (Substrate's control plane and Bree's services), `sandbox` (Substrate's workers and `atelet`, fixed size) and `build` (nothing tolerated, so the only place executors can land) |
| Postgres for Bree and Substrate | Cloud SQL for PostgreSQL 17, private IP, TLS required, IAM database authentication, backups with point-in-time recovery; databases `bree` and `atepg`; HA by variable |
| Snapshot storage | A Cloud Storage bucket (`gs://<project>-bree-snapshots/snapshots/`), and `-assets` behind a variable for microVMs |
| Registry for environment images | An Artifact Registry Docker repository |
| Workload identity | Google service accounts bound to named Kubernetes service accounts, nothing on `default` |
| A public HTTPS entry | A global static address, a GKE Ingress and a Google-managed certificate |
| The key that wraps data keys | Not built: the core has no KMS keyring yet. The `local` keyring's install key is a Kubernetes Secret |

`gke/gke` then installs Substrate v1.0.0 with its own `ate-setup` in its GKE shape (Cloud SQL
through the Auth Proxy, snapshots on Cloud Storage, gVisor only) and the chart.

## Run it from nothing

You need a Google Cloud project with billing, and:

- `gcloud` (signed in as someone who may create all of the above) with `gke-gcloud-auth-plugin`
- OpenTofu 1.9 or later, validated with 1.13.11. `BREE_TOFU=terraform` is available, but Terraform support is untested.
- kubectl, git, jq, curl, openssl and [yq](https://github.com/mikefarah/yq). The script fetches
  Helm, `ate-setup` and `kubectl-ate` itself, at the versions `release.yaml` pins (it runs
  `appliance/appliance tools`, which fetches k3d too and never uses it).
- A domain you can add A records to, for the public URL and, if different, the webhook URL.
- Quota for the shape you pick. The defaults need 56 vCPUs and 1,000 GB of balanced and SSD disk in the
  region for node disks, plus 20 GB for the builder and 50 GB per organization's build cache; a new
  free-trial project had 12 vCPUs in all regions and 250 GB.

```bash
cp modules/gcp/terraform.tfvars.example my.tfvars     # *.tfvars is gitignored; set project_id and region
BREE_GKE_VARS=$PWD/my.tfvars \
BREE_PUBLIC_URL=https://bree.example.com \
BREE_WEBHOOK_URL=https://hooks.bree.example.com \
  gke/gke up
```

`up` ends by printing the address to point your DNS at. The managed certificate is issued only
after the names resolve to it, which takes minutes to an hour (20 minutes in the first run);
`gke/gke status` shows its state.

If the host name depends on the address (a wildcard DNS name built from the IP, for example),
apply the module first, read `ingress_address` from `tofu -chdir=modules/gcp output`, then run
`up` with `BREE_GKE_SKIP_TOFU=1` and the URLs set.
Then continue with [Setting up Bree from scratch](setup.md) from step 2, using
`gke/gke setup-code` for the setup code, and run `gke/gke check-metadata` once.

State: the module keeps OpenTofu state locally in `modules/gcp` (gitignored). For anything you keep,
pass a backend with `BREE_TOFU_INIT_ARGS=-backend-config=...` after adding a `backend` block, or apply
the module yourself and run `up` with `BREE_GKE_SKIP_TOFU=1`. The state holds no passwords.

```bash
gke/gke up | down | destroy | status | check-metadata | setup-code
```

- `down` removes Bree and Substrate from the cluster. It keeps the secrets in `bree-system`, Cloud SQL, the
  buckets, the registry and the cluster, so `up` again should bring the same install back (unproven). It also deletes the executor pods, Secrets and cache volume claims the builder created, which Helm doesn't own.
- `destroy` runs `tofu destroy` once you've set `BREE_GKE_CONFIRM_DESTROY=PROJECT/CLUSTER` (read from the
  variables file, so it can be run again after a destroy that stopped part way). `up` and `destroy` first refuse
  state for another project or cluster, including when a partial destroy has left resources but no outputs. The
  cluster, the instance and the bucket refuse destruction until you set `cluster_deletion_protection`,
  `sql_deletion_protection` and `bucket_force_destroy` and apply.
- Google keeps the private services connection busy for a while after Cloud SQL is deleted (still refused
  ten minutes later in the first run), so the module abandons it on destroy and deleting the network removes
  the peering.
- **Disks behind volume claims outlive the cluster.** The builder's state claim is 20 GB, and each build cache
  claim is 50 GB. `down` keeps the builder's state claim, and GKE doesn't delete a claim's disk when the cluster
  goes. Run teardown in this order: `gke/gke down`, then
  `KUBECONFIG=.cache/gke/kubeconfig kubectl -n bree-system delete pvc --all --wait`, then `gke/gke destroy`.
  Afterwards, any disks `gcloud compute disks list` still shows need deleting.
- **Back up the install key** before you rely on the install: `bree-install-key` wraps every organization's data
  keys, and losing it loses their secrets.
  `KUBECONFIG=.cache/gke/kubeconfig kubectl -n bree-system get secret bree-install-key -o jsonpath='{.data.key}' | base64 -d`.

## Not keyless yet

| What | State |
|---|---|
| Pods to Google APIs | Keyless: Workload Identity for `atelet`, the Substrate API server, the core and the token job |
| Core and Substrate to Cloud SQL | Keyless: the Auth Proxy logs in as a service account with an OAuth token, no password |
| Snapshots | Keyless: Substrate's credential exchange impersonates a transfer account and downscopes per actor |
| Nodes pulling images | Keyless: the node service account, `roles/artifactregistry.reader` on the repository |
| **Builder and executors pushing environment images** | **Not keyless at the pod.** bree-builder reads a Docker config file and never the metadata server (`registryauth`: `authn.DefaultKeychain`). A CronJob mints an Artifact Registry access token (1 hour) every 15 minutes with `generateAccessToken` and writes it into the `bree-registry` Secret that the builder and executors already mount. The push token belongs to an account that can only read and push images in this one registry. No long-lived key exists, but a step that escapes an executor holds a valid push token for up to an hour |
| **First-time database roles** | **A password exists briefly.** Creating the roles needs a login that can `CREATE ROLE`. `up` sets a random password on Cloud SQL's built-in `postgres` user, runs the grants in a Job, deletes the Secret, then sets a new random password nobody holds. The password is on `gcloud`'s command line for those seconds. It runs once, and again only if the SQL changes |

What would close the registry gap is a change in bree-builder: executors push through the builder, or the
builder hands each build a token scoped to one repository, and `registryauth` also tries `google.Keychain`.
Executors can't hold their own Workload Identity grant: they run as `bree-system/default`, and they must not
reach the metadata server (next section).

## The metadata server

On GKE, `169.254.169.254` gives a pod its Workload Identity credentials. A sandbox or a build step must not
get that far.

- Sandboxed actors: Substrate's `ateworker` drops packets to `169.254.0.0/16` before the egress gateway.
- The egress gateway dials on an actor's behalf. At Substrate v1.0.0 it has no address filter; v1.0.1
  (upstream #3881) refuses loopback, link-local and metadata addresses. Bumping `release.yaml` needs
  `breehq/bree-substrate` to publish `ate-setup-v1.0.1` and the appliance job to pass again, so this install
  stays on v1.0.0 and does not depend on it.
- NetworkPolicies (`gke/platform/metadata-egress*.yaml`) deny `169.254.0.0/16` to the worker pods
  (`bree-sandboxes`), the executors (any pod with a `bree.dev/cache` label, which only the builder sets; the check's probe pod uses it too and avoids `app=bree-executor`, whose unknown pods the builder's reaper deletes) and the egress gateway (`app=atenet-egress`). Under
  Dataplane V2 Google documents that Pods need an explicit egress allow to `169.254.169.254` ports 80 and
  8080 to reach the metadata server, so omitting it blocks it. A policy can't stop the v1.0.0 gateway dialing
  its own loopback ports, which #3881 also covers.
- No grant exists for `bree-sandboxes/default`, `bree-system/default` or `ate-system/atenet-egress`. A stolen
  token from any of them can do nothing.
- Nodes run as a service account with only `roles/container.defaultNodeServiceAccount` and registry read, and
  `GKE_METADATA` mode on every pool, so no pod sees the node's identity except a host-network pod.
- NodeLocal DNSCache is on by default and ran on the tested cluster with kube-dns; that works. Keep kube-dns,
  and don't switch to Cloud DNS for GKE: with Cloud DNS for GKE, pods use `169.254.20.10` as their name server,
  which the policies block.

`gke/gke check-metadata` proves it on the live cluster. It starts a **control** pod (must read the metadata
server, or the probe can't succeed), an executor-labelled pod and a pod in `bree-sandboxes` (must both be
refused), and requires each to reach the internet, so a refusal can't be a broken network. It fails if a policy
is missing or a pod never became ready.

## Known gaps and things to watch

- **Executors share no pool with workers, but not by selection.** bree-builder has no node selector or toleration
  flags for the executors it creates. The `build` pool is the only untainted one, so executors can only land there
  (and so can kube-system add-ons). A selector flag in the builder would make it explicit.
- **Load balancer.** The webhook listener answers 404 to everything but `POST /webhooks/...`, on a port the core's
  readiness probe isn't on. A `BackendConfig` points its health check at the core's `/readyz` on 4100 while the
  NEG serves 4101; in the first run both backends were healthy and GitHub's deliveries arrived. The core's backend
  timeout is raised to an hour (the default is 30 seconds).
- **The egress policies.** Selecting a pod for egress makes it default-deny, and the policies allow every pod in the
  cluster plus `0.0.0.0/0` except `169.254.0.0/16`. In the first run workers, executors and the gateway all reached the
  internet and were refused the metadata server, and builds and tasks worked. Under Dataplane V2 an `ipBlock` may not
  match node or control-plane addresses, so look here first if a pod can't reach the API server.
  `check-metadata` probes an executor-shaped pod and a worker-namespace pod, not the gateway; the gateway was probed
  by hand (an ephemeral container in its pod: refused with the policy, the metadata server's answer without it).
- **Node upgrades are blocked** with a maintenance exclusion (`NO_MINOR_OR_NODE_UPGRADES` until end of support):
  an awake actor on a drained node is lost. Don't use Spot nodes for `sandbox`. Plan upgrades by suspending actors.
- **Worker count** defaults to what the sandbox pool holds: 1.5 CPU and 4 GiB each, after 1 CPU and 2 GiB per node.
  `BREE_WORKERS` overrides it. The pool is fixed size, not autoscaled.
- **Substrate's `--cordon-system-infra-components`** with an `ate-system-infra` pool, an external database and no
  `ate-postgres` pool worked in the first run.
- **Images** for the chart come from `release.yaml` (ghcr.io, public); only environment images use Artifact Registry.
  `BREE_IMAGES=local` doesn't exist on GKE.

## Rough cost

On-demand list prices in us-central1 were read from Google's Cloud Billing Catalog API on 2026-12-11. The
response wasn't kept; check the pricing calculator before you commit. The defaults are 2 zones, so each pool
has 2 nodes.

| Piece | Per hour |
|---|---|
| `system`: 2 x e2-standard-4 | $0.27 |
| `sandbox`: 2 x n2-standard-16 | $1.55 |
| `build`: 2 x n2-standard-8 | $0.78 |
| Node disks: 2 x 100 GB balanced, 2 x 200 GB SSD, 2 x 200 GB balanced | $0.18 |
| Cloud SQL db-custom-2-8192, zonal, 20 GB (HA doubles it) | $0.14 |
| GKE cluster management fee | $0.10 |
| Load balancer rules, NAT uptime, static address | $0.04 |

About **$3.05 an hour, $2,200 a month**, before NAT data processing, egress and storage. The one-zone
test shape above (`e2-standard-4`, `n2-standard-8`, `n2-standard-4`, 100 GB disks) is about **$1.05 an hour**.
