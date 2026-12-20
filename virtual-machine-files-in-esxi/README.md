# Identify the files in an ESXi virtual machine directory

For a VM called `foo`, `foo.vmdk` can be a small text descriptor while `foo-flat.vmdk` contains the disk blocks. A second disk commonly adds `foo_1.vmdk` and `foo_1-flat.vmdk`. Snapshot disks can depend on earlier files in a chain. Copying just the largest file can miss recent writes.

| File | Purpose |
| --- | --- |
| `foo.vmx`, `foo.vmtx` | Configuration for a VM or a template |
| `foo.vmxf` | Supplemental VM configuration |
| `foo.nvram` | Persistent firmware settings |
| `foo.vswp`, `vmx-foo.vswp` | Swap for the VM and its VMX process |
| `vmware.log` | VM diagnostics |
| `foo-rdm.vmdk` | Raw device mapping |
| `foo.vmss` | Suspended execution state |
| `foo.vmsd` | Snapshot metadata |
| `foo.vmsn` | State saved with a snapshot |
| `foo-000001-delta.vmdk` | Changed disk blocks for a snapshot on formats using delta extents |

Check the active disk descriptor and snapshot inventory in vSphere before moving a VM. Names and extent formats vary by datastore.
