# Arch Linux images: mkosi builds each release's rootfs with pacman.

variable "GITHUB_SHA" { default = "" }
variable "REGISTRIES" { default = ["ghcr.io/slipstage/images", "quay.io/slipstage/images"] }

function "oci_labels" {
  params = [item]
  result = {
    for key, value in {
      "org.opencontainers.image.title"         = "archlinux"
      "org.opencontainers.image.description"   = "Arch Linux is a lightweight and flexible Linux distribution that tries to Keep It Simple."
      "org.opencontainers.image.version"       = item.version
      "org.opencontainers.image.url"           = "https://github.com/slipstage/images"
      "org.opencontainers.image.documentation" = "https://github.com/slipstage/images/tree/main/os/pacman/archlinux"
      "org.opencontainers.image.source"        = "https://github.com/slipstage/images"
      "org.opencontainers.image.revision"      = GITHUB_SHA
      "org.opencontainers.image.vendor"        = "slipspace"
    } : key => value if value != ""
  }
}

# <registry>/archlinux:<tag>-<arch>, joined under <tag> once every arch is built
function "image_tags" {
  params = [tags]
  result = flatten([
    for registry in REGISTRIES : [
      for tag in tags : "${registry}/archlinux:${tag}-${split("/", BAKE_LOCAL_PLATFORM)[1]}"
    ]
  ])
}

target "default" {
  name   = "archlinux-${item.release}"
  matrix = {
    item = [
      { release = "lts", version = "rolling-linux-lts", tags = ["lts"] },
      { release = "latest", version = "rolling", tags = ["latest"] },
      { release = "devel", version = "rolling-testing", tags = ["devel"] },
    ]
  }

  # shared by every distro. a symlink to it would point outside what buildx sends
  dockerfile = "../../Dockerfile"
  pull       = true
  # Scheduled builds must pick up package updates, not a cached rootfs.
  no-cache-filter = ["rootfs"]
  # mkosi needs privileges to build the rootfs.
  entitlements = ["security.insecure"]
  contexts = {
    # mkosi and the distro keyrings, for amd64 and arm64
    mkosi-image = "docker-image://ghcr.io/muqtxdir/gh-ci/mkosi-ci:latest"
    release     = item.release
  }

  attest      = ["type=provenance,mode=max", "type=sbom"]
  output      = ["type=image,compression=zstd,oci-mediatypes=true,force-compression=true"]
  tags        = image_tags(item.tags)
  labels      = oci_labels(item)
  annotations = [for key, value in oci_labels(item) : "index,manifest:${key}=${value}"]
}
