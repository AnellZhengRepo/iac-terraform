provider "aws" {
  region = var.primary_region
  alias  = "primary"

  default_tags {
    tags = local.common_tags
  }
}

provider "aws" {
  region = var.secondary_region
  alias  = "secondary"

  default_tags {
    tags = local.common_tags
  }
}
