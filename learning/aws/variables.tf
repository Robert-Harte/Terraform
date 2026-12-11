variable "buckets_north" {
  type = map(string)
  default = {
    "backup-bucket"    = "roberts-test-backup-bucket-north"
    "terraform-bucket" = "roberts-terraform-bucket-north"
  }
}