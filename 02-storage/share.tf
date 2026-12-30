# ==============================================================================
# share.tf - the shared file system
# ------------------------------------------------------------------------------
# One Filestore share for home folders and team data, the same files in every
# session. NFS keeps each file's Linux owner and permissions, and those are
# what keep one user out of another's home.
#
# NFS has no password: whoever can reach the share can mount it. Filestore has
# a private address inside the VPC only.
# ==============================================================================

resource "google_filestore_instance" "nfs" {
  name     = "openclaw-gke-nfs"
  location = local.dir.zone
  tier     = "BASIC_HDD"

  # The smallest size, billed whether or not it is full.
  file_shares {
    name        = "openclaw"
    capacity_gb = 1024

    # Cluster nodes only. Root is needed to make home folders.
    nfs_export_options {
      ip_ranges   = ["10.0.2.0/23"]
      access_mode = "READ_WRITE"
      squash_mode = "NO_ROOT_SQUASH"
    }
  }

  networks {
    network           = local.dir.network_name
    modes             = ["MODE_IPV4"]
    reserved_ip_range = "10.0.1.0/29"
  }
}

output "nfs_handle" {
  value = join("/", ["modeInstance", google_filestore_instance.nfs.location,
  google_filestore_instance.nfs.name, "openclaw"])
}
output "nfs_ip" { value = google_filestore_instance.nfs.networks[0].ip_addresses[0] }
output "nfs_share" { value = google_filestore_instance.nfs.file_shares[0].name }
