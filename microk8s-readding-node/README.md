# MicroK8S readding node

Whole cluster died, nodes were readed with all settings reset to defaults

On **mks3**:

```bash
microk8s leave
```

On **mks1**:

```bash
microk8s remove-node mks3
```

On **mks3**:

```bash
microk8s reset
```

On **mks1**:

```bash
micrk8s add-node
```

On **mks3**:

```bash
microk8s join 192.168.5.107:25000/xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx/xxxxxxxxxxxx
```

After, did the same on mks2 and kms3, note - on mks3 all plugins were enabled, probably that was root cause of issue
