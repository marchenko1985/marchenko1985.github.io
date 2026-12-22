# Pass build inputs to a Kubernetes pod through annotations

My Terminator prototype split a repository webhook into two decisions. The first pod checked out the commit and decided what to build. The next needed a Dockerfile, build context and image name. I wanted to pass those values without editing individual entries in a container's environment array.

The trick was to define the mapping once in the pod template using the [Downward API](https://kubernetes.io/docs/concepts/workloads/pods/downward-api/). The launcher only changes annotations. A container reads ordinary environment variables.

## Try the handoff without a registry

Save this reduced template as `probe.json`. I replaced the build with a print so the experiment needs neither a repository nor push credentials.

```json
{
  "apiVersion": "v1",
  "kind": "Pod",
  "metadata": {"generateName": "build-", "annotations": {}},
  "spec": {
    "restartPolicy": "Never",
    "containers": [{
      "name": "probe",
      "image": "busybox:1.36",
      "command": ["sh", "-c", "printf '%s\\n' \"$COMMIT\" \"$DOCKERFILE\""],
      "env": [
        {"name": "COMMIT", "valueFrom": {"fieldRef": {
          "fieldPath": "metadata.annotations['commit']"
        }}},
        {"name": "DOCKERFILE", "valueFrom": {"fieldRef": {
          "fieldPath": "metadata.annotations['dockerfile']"
        }}}
      ]
    }]
  }
}
```

```powershell
$pod = Get-Content ./probe.json -Raw | ConvertFrom-Json -AsHashtable
$pod.metadata.annotations.commit = 'abc123'
$pod.metadata.annotations.dockerfile = 'api/Dockerfile'
$manifest = $pod | ConvertTo-Json -Depth 100
$name = $manifest | kubectl create -f - -o name
kubectl logs -f $name
kubectl delete $name
```

The expected lines are `abc123` and `api/Dockerfile`. The depth argument matters because PowerShell's default JSON depth of two loses nested fields. Environment variables are a snapshot at container startup. Changing the annotation later won't update the running process.

## What the archived pipeline actually did

The webhook extracted a repository and commit. It read `.spec.template` from an existing Job called `decider`, filled the annotations, added `apiVersion: v1`, `kind: Pod` and `generateName`, then piped JSON to `kubectl create`. The decider repeated that process with a second template called `docker`, adding `dockerfile`, `context` and `name`.

The prototype looked for files whose names contained Dockerfile and whose first line began with `FROM `. It tried to read `LABEL name=...` and `LABEL context=...` when exactly one matched. Multiple Dockerfiles were unfinished. A comment, syntax directive or leading `ARG` could hide a valid Dockerfile. I would use a reviewed list of build targets and pass the same immutable commit to both stages.

I would also keep a clean template under version control. Copying a live Job's pod template can carry controller labels into a standalone pod. For retries and completion tracking create a fresh Job and put the annotations on **spec.template.metadata**, where the pod can see them. Annotations on the Job itself won't do it.

Treat webhook inputs as untrusted. Verify the sender and repository, constrain build paths and keep credentials out of annotations. Permission to create pods is powerful. I would isolate the launcher and builders in a dedicated namespace with restricted service accounts.
