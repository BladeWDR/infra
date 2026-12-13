# Per-node layout for pve02 (pve01-03 cluster).
# Layout only — the cluster token + build password come from cluster.pkrvars.hcl
# (gitignored, passed with the first -var-file). Secrets never live here.
#
# Fill in the storage / ISO values for THIS node.
#   pvesm storage list   -> pool names
#   pvecm nodes          -> node names (this file is the build host for pve02)

proxmox_url  = "https://pve02.bladewdr.xyz:8006/api2/json"
proxmox_node = "pve02"

network_bridge          = "vmbr0"
disk_storage            = "data"
cloud_init_storage_pool = "data"
efi_storage_pool        = "data"
iso_file                = "local:iso/debian-13.8.0-amd64-netinst.iso"
vm_id                   = "9002"
template_name           = "debian13-cloudinit-pve02"

# Only uncomment if this node's ISO differs from the default in debian13.pkr.hcl.
# iso_checksum = "sha256:<this node's iso checksum>"
