# Sync Azure KeyVault secrets into Kubernetes

If, for some reasone, you want some secrets to be stored in KeyValut and side by side you want them in Kubernetes you have few options

- Secrets CSI - powerfull but is like a portal to the hell
- External Secrets Operator - deploys quadrillion of CRD, deplyoemtns and so on aka overcomplicated (but still chosen)

Here, I'm noting for my self how similar thing may be achieved without relying on 3rd party dependencies

Here is wanted pieces described via Terraform

[Full example `terraform.tf`](terraform.tf.txt)

Nothing special here, we are creating key vault, and service account and adjusting few related settings

From a Kubernetes side we gonna need:

`kustomization.yml`

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
resources:
  - serviceaccount.yml
  - clusterrolebinding.yml
  - cronjob.yml
configMapGenerator:
  - name: example
    files:
      - sync.ps1
generatorOptions:
  disableNameSuffixHash: true
```

I am ommiting service account and cluster role binding - nothing interesting there (but do not forget about `azure.workload.identity/use` label)

Cron job is as simple as

`cronjob.yml`

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: example
spec:
  suspend: true
  schedule: "0 0 * * *"
  successfulJobsHistoryLimit: 1
  failedJobsHistoryLimit: 1
  jobTemplate:
    spec:
      template:
        metadata:
          labels:
            azure.workload.identity/use: "true"
        spec:
          serviceAccountName: example
          restartPolicy: Never
          containers:
            - name: example
              image: mcr.microsoft.com/powershell
              command:
                - /bin/pwsh
                - /example/sync.ps1
              volumeMounts:
                - name: example
                  mountPath: /example
          volumes:
            - name: example
              configMap:
                name: example
```

As you may guess, nothing special here as well, once a while we are running sync script

`sync.ps1`

```powershell
$secretName = 'example'
$namespace = (Get-Content /var/run/secrets/kubernetes.io/serviceaccount/namespace)
$body = @{
  apiVersion = 'v1'
  kind       = 'Secret'
  metadata   = @{
    name      = $secretName
    namespace = $namespace
  }
  data       = @{
    # foo = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('bar'))
  }
}

$secret = Invoke-RestMethod "https://$($env:KUBERNETES_SERVICE_HOST)/api/v1/namespaces/$namespace/secrets/$secretName" -Headers @{ authorization = "Bearer $(Get-Content /var/run/secrets/kubernetes.io/serviceaccount/token)" } -SkipCertificateCheck -SkipHttpErrorCheck -StatusCodeVariable status
if ($status -ne 200) {
  $secret = Invoke-RestMethod -Method Post "https://$($env:KUBERNETES_SERVICE_HOST)/api/v1/namespaces/$namespace/secrets" -Headers @{ authorization = "Bearer $(Get-Content /var/run/secrets/kubernetes.io/serviceaccount/token)" } -SkipCertificateCheck -ContentType "application/json" -Body (ConvertTo-Json -Depth 100 -InputObject $body)
}
else {
  $secret.data.PSObject.Properties | ForEach-Object {
    $body.data[$_.Name] = $_.Value
  }
}

$changed = $false
$token = $(Invoke-RestMethod -Method Post "https://login.microsoftonline.com/$($env:AZURE_TENANT_ID)/oauth2/v2.0/token" -ContentType "application/x-www-form-urlencoded" -Body "scope=https%3A%2F%2Fmactemp3.vault.azure.net%2F.default&client_id=$($env:AZURE_CLIENT_ID)&client_assertion_type=urn%3Aietf%3Aparams%3Aoauth%3Aclient-assertion-type%3Ajwt-bearer&client_assertion=$(Get-Content $env:AZURE_FEDERATED_TOKEN_FILE)&grant_type=client_credentials" | Select-Object -ExpandProperty access_token)
$urls = Invoke-RestMethod "https://example.vault.azure.net/secrets?api-version=7.4" -Headers @{ authorization = "Bearer $token" } | Select-Object -ExpandProperty value | Select-Object -ExpandProperty id
foreach ($url in $urls) {
  $name = $url.Split("/")[-1]
  $value = Invoke-RestMethod "$($url)?api-version=7.4" -Headers @{ authorization = "Bearer $token" } | Select-Object -ExpandProperty value
  $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($value))
  if ($encoded -ne $body.data[$name]) {
    $body.data.$name = $encoded
    $changed = $true
  }
}

if ($changed) {
  Invoke-RestMethod -Method Put "https://$($env:KUBERNETES_SERVICE_HOST)/api/v1/namespaces/$namespace/secrets/$secretName" -Headers @{ authorization = "Bearer $(Get-Content /var/run/secrets/kubernetes.io/serviceaccount/token)" } -SkipCertificateCheck -ContentType "application/json" -Body (ConvertTo-Json -Depth 100 -InputObject $body)
}
else {
  Write-Host "No changes"
}
```

here we are exchanging kubernetes token provided by azure workload identity to access token

retrieving list of secrets from key vault

and updating kubernetes secret if needed

profit

Why I do like this approach - it is 40 LoC of plain script that we may run any time we want, compare this to number of thigs being deployed by default out of the box by
