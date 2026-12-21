param(
    [Parameter(Mandatory)] [string] $Environment,
    [Parameter(Mandatory)] [object] $State
)

$kinds = @{
    cluster_role = 'ClusterRole'
    config_map = 'ConfigMap'
    daemon_set = 'DaemonSet'
    deployment = 'Deployment'
    ingress = 'Ingress'
    namespace = 'Namespace'
    role_binding = 'RoleBinding'
    secret = 'Secret'
    service = 'Service'
    service_account = 'ServiceAccount'
    stateful_set = 'StatefulSet'
}

function Read-KubernetesModule($Module) {
    foreach ($r in $Module.resources) {
        if ($r.mode -ne 'managed' -or
            $r.provider_name -ne 'registry.terraform.io/hashicorp/kubernetes') { continue }
        $v = $r.values
        if ($r.type -eq 'kubernetes_manifest') {
            $obj = $v.object
            if (!$obj.metadata.name) { $obj = $v.manifest }
            $kind = $obj.kind
            $meta = $obj.metadata
        } else {
            $type = $r.type -replace '^kubernetes_', '' -replace '_v1$', ''
            $kind = $kinds[$type]
            $meta = @($v.metadata)[0]
        }
        [pscustomobject]@{
            Environment = $Environment
            Address = $r.address
            Kind = $kind
            Namespace = $meta.namespace
            Name = $meta.name
            NeedsReview = !$kind -or !$meta.name
        }
    }
    foreach ($child in $Module.child_modules) {
        Read-KubernetesModule $child
    }
}

if (!$State.values.root_module) { throw 'Expected terraform show -json state with a root module' }
Read-KubernetesModule $State.values.root_module
