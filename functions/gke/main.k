
import models.io.upbound.gcpm.cloudplatform.v1beta1 as cloudplatformv1beta1
import models.io.upbound.gcpm.container.v1beta1 as containerv1beta1
import models.io.crossplane.helmm.v1beta1 as helmv1beta1
import models.io.crossplane.kubernetesm.v1alpha1 as kubernetesv1alpha1
import models.io.k8s.api.core.v1 as corev1
import base64

oxr = option("params").oxr # observed composite resource
_ocds = option("params")?.ocds or {}
_dxr = option("params").dxr # desired composite resource
params = oxr.spec.parameters
providerConfigRefName = params.providerConfigName or "default"
_workloadIdentityEnabled = params?.workloadIdentity?.enabled if params?.workloadIdentity?.enabled != Undefined else True

# Get status information from observed composed resources using correct access pattern
_service_account_id = _ocds?.serviceaccount?.Resource?.status?.atProvider?.id or ""
_service_account_email = _ocds?.serviceaccount?.Resource?.status?.atProvider?.email or ""
_cluster_project_id = _ocds?.gkecluster?.Resource?.status?.atProvider?.project or ""

# Check if ServiceAccount is ready before using it in cluster configuration
_serviceAccountReadyCondition = [condition for condition in (_ocds?.serviceaccount?.Resource?.status?.conditions or []) if condition.type == "Ready" and condition.status == "True"]
_isServiceAccountReady = len(_serviceAccountReadyCondition) > 0

# Extract project ID from service account status (used as a fallback)
_derived_project_id = ""
if _service_account_id:
    # Format: "projects/test-project-123/serviceAccounts/email"
    # Split by "/" and take the element at index 1
    parts = _service_account_id.split("/")
    if len(parts) >= 2 and parts[0] == "projects":
        _derived_project_id = parts[1]

# Get project ID from GKE cluster status (fallback)
if not _derived_project_id and _cluster_project_id:
    _derived_project_id = _cluster_project_id

# Prefer the explicit params.project; fall back to the runtime-derived project id.
_project_id = params.project or _derived_project_id

_metadata = lambda name: str -> any {
    {
        annotations = {"krm.kcl.dev/composition-resource-name" = name}
    }
}

_defaults = {
    managementPolicies = params.managementPolicies or ["*"]
    if providerConfigRefName:
        providerConfigRef = {
            kind = "ProviderConfig"
            name = providerConfigRefName
        }
}

_connection_secret_name = lambda suffix: str -> str {
    "{}-{}".format(params.id, suffix)
}

# Create service account and IAM resources first
_base_items = [
    cloudplatformv1beta1.ServiceAccount{
        metadata = _metadata("serviceaccount") | {
            annotations = {
                "crossplane.io/external-name" = params.id
                "krm.kcl.dev/composition-resource-name" = "serviceaccount"
            }
        }
        spec = _defaults | {
            forProvider = {
                displayName = params.id
            }
        }
    }
    cloudplatformv1beta1.ServiceAccountKey{
        metadata = _metadata("serviceaccountkey")
        spec = _defaults | {
            forProvider = {
                serviceAccountIdSelector = {
                    matchControllerRef = True
                }
            }
            writeConnectionSecretToRef = {
                name = _connection_secret_name("sakey")
            }
        }
    }
]

# Create GKE cluster and dependent resources only when service account is ready
_gke_items = [] if not (_service_account_email and _isServiceAccountReady) else [
    cloudplatformv1beta1.ProjectIAMMember{
        metadata = _metadata("projectiammember") | {
            annotations = {
                "crossplane.io/external-name" = params.id
                "krm.kcl.dev/composition-resource-name" = "projectiammember"
            }
        }
        spec = _defaults | {
            forProvider = {
                role = "roles/container.admin"
                member = "serviceAccount:{}".format(_service_account_email)
                project = _project_id
            }
        }
    }
    containerv1beta1.Cluster{
        metadata = _metadata("gkecluster")
        spec = _defaults | {
            forProvider = {
                location = params.region
                deletionProtection = False
                enableIntranodeVisibility = True
                initialNodeCount = 1
                ipAllocationPolicy = {
                    clusterSecondaryRangeName = "pods"
                    servicesSecondaryRangeName = "services"
                }
                loggingService = "logging.googleapis.com/kubernetes"
                monitoringService = "monitoring.googleapis.com/kubernetes"
                networkSelector = {
                    matchLabels = {
                        "networks.gcp.platform.upbound.io/network-id" = params.id
                    }
                }
                subnetworkSelector = {
                    matchLabels = {
                        "networks.gcp.platform.upbound.io/network-id" = params.id
                    }
                }
                **({nodeVersion = params.version} if params.version != "latest" else {})
                **({minMasterVersion = params.version} if params.version != "latest" else {})
                nodeConfig = {
                    serviceAccount = _service_account_email
                }
                **({workloadIdentityConfig = {
                    workloadPool = "{}.svc.id.goog".format(_project_id)
                }} if _workloadIdentityEnabled else {})
            }
            writeConnectionSecretToRef = {
                name = _connection_secret_name("gkecluster")
            }
        }
    }
    containerv1beta1.NodePool{
        metadata = _metadata("node-pool")
        spec = _defaults | {
            forProvider = {
                location = params.region
                autoscaling = {
                    maxNodeCount = params.nodes.count
                    minNodeCount = params.nodes.count
                }
                clusterSelector = {
                    matchControllerRef = True
                }
                initialNodeCount = params.nodes.count
                management = {
                    autoRepair = True
                    autoUpgrade = True
                }
                maxPodsPerNode = 55
                nodeConfig = {
                    diskSizeGb = params.nodes?.diskSizeGb or 20
                    imageType = "COS_CONTAINERD"
                    machineType = params.nodes.instanceType
                    metadata = {
                        "disable-legacy-endpoints" = "true"
                    }
                    oauthScopes = [
                        "https://www.googleapis.com/auth/cloud-platform"
                    ]
                    preemptible = True
                    shieldedInstanceConfig = {
                        enableIntegrityMonitoring = True
                        enableSecureBoot = True
                    }
                    serviceAccount = _service_account_email
                    **({workloadMetadataConfig = {
                        mode = "GKE_METADATA"
                    }} if _workloadIdentityEnabled else {})
                }
            }
        }
    }
    helmv1beta1.ProviderConfig{
        metadata = _metadata("providerConfigHelm") | {
            name = params.id
            namespace = oxr.metadata.namespace
            annotations = {
                "krm.kcl.dev/composition-resource-name" = "providerConfigHelm"
                "krm.kcl.dev/ready" = "True"
            }
        }
        spec = {
            credentials = {
                secretRef = {
                    key = "kubeconfig"
                    name = _connection_secret_name("gkecluster")
                    namespace = oxr.metadata.namespace
                }
                source = "Secret"
            }
            identity = {
                secretRef = {
                    key = "private_key"
                    name = _connection_secret_name("sakey")
                    namespace = oxr.metadata.namespace
                }
                source = "Secret"
                type = "GoogleApplicationCredentials"
            }
        }
    }
    kubernetesv1alpha1.ProviderConfig{
        metadata = _metadata("providerConfigKubernetes") | {
            name = params.id
            namespace = oxr.metadata.namespace
            annotations = {
                "krm.kcl.dev/composition-resource-name" = "providerConfigKubernetes"
                "krm.kcl.dev/ready" = "True"
            }
        }
        spec = {
            credentials = {
                secretRef = {
                    key = "kubeconfig"
                    name = _connection_secret_name("gkecluster")
                    namespace = oxr.metadata.namespace
                }
                source = "Secret"
            }
            identity = {
                secretRef = {
                    key = "private_key"
                    name = _connection_secret_name("sakey")
                    namespace = oxr.metadata.namespace
                }
                source = "Secret"
                type = "GoogleApplicationCredentials"
            }
        }
    }
    kubernetesv1alpha1.Object{
        metadata = _metadata("workloadIdentitySettings") | {
            name = "{}-workload-identity-settings".format(params.id)
            namespace = oxr.metadata.namespace
        }
        spec = {
            managementPolicies = ["Create", "Observe", "Update", "LateInitialize"]
            providerConfigRef = {
                kind = "ProviderConfig"
                name = params.id
            }
            forProvider = {
                manifest = {
                    apiVersion = "v1"
                    kind = "ConfigMap"
                    metadata = {
                        name = "{}-workload-identity-settings".format(params.id)
                        namespace = "default"
                    }
                    data = {
                        **({gkeProject = _project_id} if _project_id else {})
                    }
                }
            }
        }
    }
    corev1.Secret{
        metadata = {
            name = "{}-connection".format(oxr.metadata.name)
            namespace = oxr.metadata.namespace
            annotations = {
                "krm.kcl.dev/composition-resource-name" = "connection-secret"
            }
            labels = {
                "crossplane.io/composite" = oxr.metadata.name
            }
        }
        type = "connection.crossplane.io/v1alpha1"
        if "gkecluster" in _ocds:
            data = {
                # Password comes pre-encoded from managed resource's connection secret
                kubeconfig = _ocds["gkecluster"].ConnectionDetails?.kubeconfig or ""
            }
        else:
            data = {}
    }
]

# Read the observed NodePool nodeConfig. upjet serializes nodeConfig as either a
# single object or a single-element list depending on the provider version, so
# handle both shapes; fall back to the desired machineType when unset.
_nodepool_node_config = _ocds?["node-pool"]?.Resource?.status?.atProvider?.nodeConfig
_nodepool_node_config_obj = (_nodepool_node_config[0] if len(_nodepool_node_config) > 0 else {}) if typeof(_nodepool_node_config) == "list" else (_nodepool_node_config or {})
_nodepool_machine_type = _nodepool_node_config_obj?.machineType or params.nodes.instanceType

# Observed cluster metadata name, falling back to the params.id external name.
_observed_cluster_name = _ocds?.gkecluster?.Resource?.metadata?.name or params.id

# Surface typed status into the freeform status.gke so higher-level
# configurations (e.g. configuration-gcp-ctp) can compose a GKE XR and read the
# resolved project, workload pool, kubeconfig secret and running machine type
# instead of composing their own observe-only managed resources. Emit a minimal
# status patch on the composite (apiVersion/kind/metadata carry identity; the
# rest of the spec is left untouched so function-auto-ready still aggregates
# composed-resource readiness).
_status_patch = {
    apiVersion: _dxr.apiVersion
    kind: _dxr.kind
    metadata: {
        name: oxr.metadata.name
        namespace: oxr.metadata.namespace
    }
    status: {
        gke: {
            clusterName: _observed_cluster_name
            project: _project_id
            workloadPool: "{}.svc.id.goog".format(_project_id)
            kubeconfigSecretRef: {
                name: "{}-connection".format(oxr.metadata.name)
                namespace: oxr.metadata.namespace
                key: "kubeconfig"
            }
            nodePool: {
                instanceType: _nodepool_machine_type
            }
        }
    }
}

# Deletion ordering. Every Release / Object that runs in this cluster uses one
# of the ProviderConfigs above, and a ProviderConfig can't be deleted while a
# managed resource still uses it. Keeping the cluster (and with it the
# kubeconfig in its connection secret), the node pool and the credentials the
# ProviderConfigs authenticate with (the service account, the key secret and
# its container.admin IAM binding) until both ProviderConfigs are gone
# therefore lets every in-cluster resource uninstall first, whoever composed
# it. Without this, the cluster goes first, those resources can no longer
# connect and hang in deletion, and cloud resources their workloads created
# (load balancers, disks) leak.
_usageOf = [
    {name = "gkecluster", apiVersion = "container.gcp.m.upbound.io/v1beta1", kind = "Cluster"}
    {name = "node-pool", apiVersion = "container.gcp.m.upbound.io/v1beta1", kind = "NodePool"}
    {name = "serviceaccount", apiVersion = "cloudplatform.gcp.m.upbound.io/v1beta1", kind = "ServiceAccount"}
    {name = "serviceaccountkey", apiVersion = "cloudplatform.gcp.m.upbound.io/v1beta1", kind = "ServiceAccountKey"}
    {name = "projectiammember", apiVersion = "cloudplatform.gcp.m.upbound.io/v1beta1", kind = "ProjectIAMMember"}
]
_usageBy = [
    {name = "providerConfigHelm", apiVersion = "helm.m.crossplane.io/v1beta1", kind = "ProviderConfig"}
    {name = "providerConfigKubernetes", apiVersion = "kubernetes.m.crossplane.io/v1alpha1", kind = "ProviderConfig"}
]
# The loop variables must not be named `of` / `by`: KCL resolves an unquoted
# dict key that matches a variable in scope to that variable's value. The keys
# are quoted for the same reason.
_usage_items = [
    {
        apiVersion = "protection.crossplane.io/v1beta1"
        kind = "Usage"
        metadata = _metadata("usage-{}-by-{}".format(used.name, user.name))
        spec = {
            replayDeletion = True
            reason = "{} must stay until every in-cluster resource using {} is deleted".format(used.name, user.name)
            "of" = {
                apiVersion = used.apiVersion
                kind = used.kind
                resourceRef = {name = _ocds[used.name].Resource.metadata.name}
            }
            "by" = {
                apiVersion = user.apiVersion
                kind = user.kind
                resourceRef = {name = _ocds[user.name].Resource.metadata.name}
            }
        }
    }
    for used in _usageOf for user in _usageBy if used.name in _ocds and user.name in _ocds
]

items = _base_items + _gke_items + _usage_items + [_status_patch]
