
import models.io.upbound.dev.meta.v1alpha1 as metav1alpha1
import models.io.upbound.gcpm.cloudplatform.v1beta1 as cloudplatformv1beta1
import models.io.upbound.gcpm.container.v1beta1 as containerv1beta1
import models.io.upbound.platform.gcp.v1alpha1 as platformgcpv1alpha1
import models.io.crossplane.helmm.v1beta1 as helmv1beta1
import models.io.crossplane.kubernetesm.v1alpha1 as kubernetesv1alpha1
import models.io.k8s.api.core.v1 as corev1

_items = [
    metav1alpha1.CompositionTest {
        metadata.name: "test-gke-cluster"
        spec = {
            assertResources: [
                platformgcpv1alpha1.GKE{
                    metadata = {
                        name = "configuration-gcp-gke"
                        namespace = "default"
                    }
                    spec = {
                        parameters = {
                            id = "configuration-gcp-gke"
                            project = "test-project-123"
                            region = "us-west2"
                            version = "1.34"
                            nodes = {
                                count = 1
                                instanceType = "e2-standard-2"
                            }
                            managementPolicies = ["*"]
                            providerConfigName = "default"
                        }
                    }
                    status = {
                        gke = {
                            clusterName = "configuration-gcp-gke"
                            project = "test-project-123"
                            workloadPool = "test-project-123.svc.id.goog"
                            kubeconfigSecretRef = {
                                name = "configuration-gcp-gke-connection"
                                namespace = "default"
                                key = "kubeconfig"
                            }
                            nodePool = {
                                instanceType = "n2-standard-4"
                            }
                        }
                    }
                }
                cloudplatformv1beta1.ServiceAccount{
                    metadata = {
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                        annotations = {
                            "crossplane.io/external-name" = "configuration-gcp-gke"
                        }
                    }
                    spec = {
                        managementPolicies = ["*"]
                        forProvider = {
                            displayName = "configuration-gcp-gke"
                        }
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name = "default"
                        }
                    }
                }
                cloudplatformv1beta1.ServiceAccountKey{
                    metadata = {
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                    }
                    spec = {
                        managementPolicies = ["*"]
                        forProvider = {
                            serviceAccountIdSelector = {
                                matchControllerRef = True
                            }
                        }
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name = "default"
                        }
                        writeConnectionSecretToRef = {
                            name = "configuration-gcp-gke-sakey"
                        }
                    }
                }
                cloudplatformv1beta1.ProjectIAMMember{
                    metadata = {
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                        annotations = {
                            "crossplane.io/external-name" = "configuration-gcp-gke"
                        }
                    }
                    spec = {
                        managementPolicies = ["*"]
                        forProvider = {
                            role = "roles/container.admin"
                            member = "serviceAccount:test-sa@test-project-123.iam.gserviceaccount.com"
                            project = "test-project-123"
                        }
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name = "default"
                        }
                    }
                }
                containerv1beta1.Cluster{
                    metadata = {
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                    }
                    spec = {
                        managementPolicies = ["*"]
                        forProvider = {
                            location = "us-west2"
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
                                    "networks.gcp.platform.upbound.io/network-id" = "configuration-gcp-gke"
                                }
                            }
                            subnetworkSelector = {
                                matchLabels = {
                                    "networks.gcp.platform.upbound.io/network-id" = "configuration-gcp-gke"
                                }
                            }
                            nodeVersion = "1.34"
                            minMasterVersion = "1.34"
                            nodeConfig = {
                                serviceAccount = "test-sa@test-project-123.iam.gserviceaccount.com"
                            }
                            workloadIdentityConfig = {
                                workloadPool = "test-project-123.svc.id.goog"
                            }
                        }
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name = "default"
                        }
                        writeConnectionSecretToRef = {
                            name = "configuration-gcp-gke-gkecluster"
                        }
                    }
                }
                containerv1beta1.NodePool{
                    metadata = {
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                    }
                    spec = {
                        managementPolicies = ["*"]
                        forProvider = {
                            location = "us-west2"
                            autoscaling = {
                                maxNodeCount = 1
                                minNodeCount = 1
                            }
                            clusterSelector = {
                                matchControllerRef = True
                            }
                            initialNodeCount = 1
                            management = {
                                autoRepair = True
                                autoUpgrade = True
                            }
                            maxPodsPerNode = 55
                            nodeConfig = {
                                diskSizeGb = 20
                                imageType = "COS_CONTAINERD"
                                machineType = "e2-standard-2"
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
                                serviceAccount = "test-sa@test-project-123.iam.gserviceaccount.com"
                                workloadMetadataConfig = {
                                    mode = "GKE_METADATA"
                                }
                            }
                        }
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name = "default"
                        }
                    }
                }
                helmv1beta1.ProviderConfig{
                    metadata = {
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                        name = "configuration-gcp-gke"
                        namespace = "default"
                        annotations = {
                            "crossplane.io/composition-resource-name" = "providerConfigHelm"
                        }
                    }
                    spec = {
                        credentials = {
                            secretRef = {
                                key = "kubeconfig"
                                name = "configuration-gcp-gke-gkecluster"
                                namespace = "default"
                            }
                            source = "Secret"
                        }
                        identity = {
                            secretRef = {
                                key = "private_key"
                                name = "configuration-gcp-gke-sakey"
                                namespace = "default"
                            }
                            source = "Secret"
                            type = "GoogleApplicationCredentials"
                        }
                    }
                }
                kubernetesv1alpha1.ProviderConfig{
                    metadata = {
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                        name = "configuration-gcp-gke"
                        namespace = "default"
                        annotations = {
                            "crossplane.io/composition-resource-name" = "providerConfigKubernetes"
                        }
                    }
                    spec = {
                        credentials = {
                            secretRef = {
                                key = "kubeconfig"
                                name = "configuration-gcp-gke-gkecluster"
                                namespace = "default"
                            }
                            source = "Secret"
                        }
                        identity = {
                            secretRef = {
                                key = "private_key"
                                name = "configuration-gcp-gke-sakey"
                                namespace = "default"
                            }
                            source = "Secret"
                            type = "GoogleApplicationCredentials"
                        }
                    }
                }
                kubernetesv1alpha1.Object{
                    metadata = {
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                        name = "configuration-gcp-gke-workload-identity-settings"
                        namespace = "default"
                    }
                    spec = {
                        managementPolicies = ["Create", "Observe", "Update", "LateInitialize"]
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name = "configuration-gcp-gke"
                        }
                        forProvider = {
                            manifest = {
                                apiVersion = "v1"
                                kind = "ConfigMap"
                                metadata = {
                                    name = "configuration-gcp-gke-workload-identity-settings"
                                    namespace = "default"
                                }
                                data = {
                                    gkeProject = "test-project-123"
                                }
                            }
                        }
                    }
                }
                corev1.Secret{
                    metadata = {
                        name = "configuration-gcp-gke-connection"
                        namespace = "default"
                        annotations = {
                            "crossplane.io/composition-resource-name" = "connection-secret"
                        }
                        labels = {
                            "crossplane.io/composite" = "configuration-gcp-gke"
                        }
                    }
                    type = "connection.crossplane.io/v1alpha1"
                }
            ]
            compositionPath: "apis/gke/composition.yaml"
            xrPath: "examples/gke-xr.yaml"
            xrdPath: "apis/gke/definition.yaml"
            timeoutSeconds: 60
            validate: False
            observedResources: [
                cloudplatformv1beta1.ServiceAccount{
                    metadata = {
                        name: "configuration-gcp-gke"
                        namespace: "default"
                        annotations = {
                            "crossplane.io/composition-resource-name": "serviceaccount"
                        }
                    }
                    spec = {
                        forProvider = {
                            displayName: "test-service-account"
                        }
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name: "default"
                        }
                    }
                    status = {
                        atProvider = {
                            id: "projects/test-project-123/serviceAccounts/test-sa@test-project-123.iam.gserviceaccount.com"
                            email: "test-sa@test-project-123.iam.gserviceaccount.com"
                        }
                        conditions = [
                            {
                                type: "Ready"
                                status: "True"
                                lastTransitionTime: "2024-01-01T00:00:00Z"
                                reason: "Available"
                            }
                        ]
                    }
                }
                containerv1beta1.Cluster{
                    metadata = {
                        name: "configuration-gcp-gke"
                        namespace: "default"
                        annotations = {
                            "crossplane.io/composition-resource-name": "gkecluster"
                        }
                    }
                    spec = {
                        forProvider = {
                            location: "us-west2"
                        }
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name: "default"
                        }
                    }
                    status = {
                        atProvider = {
                            project: "test-project-123"
                        }
                    }
                }
                containerv1beta1.NodePool{
                    metadata = {
                        name: "configuration-gcp-gke"
                        namespace: "default"
                        annotations = {
                            "crossplane.io/composition-resource-name": "node-pool"
                        }
                    }
                    spec = {
                        forProvider = {
                            location: "us-west2"
                        }
                        providerConfigRef = {
                            kind = "ProviderConfig"
                            name: "default"
                        }
                    }
                    status = {
                        atProvider = {
                            nodeConfig = {
                                machineType: "n2-standard-4"
                            }
                        }
                    }
                }
            ]
        }
    }
]

# Deletion ordering: once the ProviderConfigs and the resources they depend on
# exist, the cluster, the node pool and the ProviderConfigs' credentials (service
# account, key, IAM binding) are each guarded by both ProviderConfigs, so
# in-cluster Releases / Objects are deleted first. Every observed resource gets
# its own name, so each reference is shown to point at the right resource.
_observedName = lambda resName: str -> str {
    "configuration-gcp-gke-{}".format(resName.lower())
}
_withName = lambda res: any, resName: str -> any {
    res | {
        metadata = {
            name = _observedName(resName)
            namespace = "default"
            annotations = {"crossplane.io/composition-resource-name" = resName}
        }
    }
}
_usedResources = [
    {resName = "gkecluster", apiVersion = "container.gcp.m.upbound.io/v1beta1", kind = "Cluster"}
    {resName = "node-pool", apiVersion = "container.gcp.m.upbound.io/v1beta1", kind = "NodePool"}
    {resName = "serviceaccount", apiVersion = "cloudplatform.gcp.m.upbound.io/v1beta1", kind = "ServiceAccount"}
    {resName = "serviceaccountkey", apiVersion = "cloudplatform.gcp.m.upbound.io/v1beta1", kind = "ServiceAccountKey"}
    {resName = "projectiammember", apiVersion = "cloudplatform.gcp.m.upbound.io/v1beta1", kind = "ProjectIAMMember"}
]
_usingProviderConfigs = [
    {resName = "providerConfigHelm", apiVersion = "helm.m.crossplane.io/v1beta1"}
    {resName = "providerConfigKubernetes", apiVersion = "kubernetes.m.crossplane.io/v1alpha1"}
]
_baseObserved = {r.metadata.annotations["crossplane.io/composition-resource-name"] = r for r in _items[0].spec.observedResources}

_items += [
    metav1alpha1.CompositionTest {
        metadata.name: "deletion-ordering-usages"
        spec = {
            compositionPath: "apis/gke/composition.yaml"
            xrPath: "examples/gke-xr.yaml"
            xrdPath: "apis/gke/definition.yaml"
            timeoutSeconds: 60
            validate: False
            observedResources: [
                _withName(_baseObserved["serviceaccount"], "serviceaccount")
                _withName(_baseObserved["gkecluster"], "gkecluster")
                _withName(_baseObserved["node-pool"], "node-pool")
                _withName(cloudplatformv1beta1.ServiceAccountKey{
                    spec.forProvider.serviceAccountIdSelector.matchControllerRef = True
                }, "serviceaccountkey")
                _withName(cloudplatformv1beta1.ProjectIAMMember{
                    spec.forProvider = {
                        role = "roles/container.admin"
                        member = "serviceAccount:test-sa@test-project-123.iam.gserviceaccount.com"
                        project = "test-project-123"
                    }
                }, "projectiammember")
                _withName(helmv1beta1.ProviderConfig{
                    spec.credentials.source = "Secret"
                }, "providerConfigHelm")
                _withName(kubernetesv1alpha1.ProviderConfig{
                    spec.credentials.source = "Secret"
                }, "providerConfigKubernetes")
            ]
            # Loop variables are not named `of` / `by`: KCL would resolve the
            # unquoted spec keys below to them, and the assertion would then
            # match a malformed Usage. The whole spec is asserted so no field
            # can go missing unnoticed.
            assertResources: [
                {
                    apiVersion = "protection.crossplane.io/v1beta1"
                    kind = "Usage"
                    metadata.annotations = {
                        "crossplane.io/composition-resource-name" = "usage-{}-by-{}".format(used.resName, user.resName)
                    }
                    spec = {
                        replayDeletion = True
                        reason = "{} must stay until every in-cluster resource using {} is deleted".format(used.resName, user.resName)
                        "of" = {
                            apiVersion = used.apiVersion
                            kind = used.kind
                            resourceRef = {name = _observedName(used.resName)}
                        }
                        "by" = {
                            apiVersion = user.apiVersion
                            kind = "ProviderConfig"
                            resourceRef = {name = _observedName(user.resName)}
                        }
                    }
                }
                for used in _usedResources for user in _usingProviderConfigs
            ]
        }
    }
]
items = _items
