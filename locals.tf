locals {

  prefix = var.prefix

  region = var.region
  zone   = var.zone
  zone2  = var.zone2

  # Machine family detection and configuration
  machine_family = split("-", var.fortigate_machine_type)[0]
  is_c4_family   = contains(["c4", "c4a"], local.machine_family)
  is_c4a_family  = local.machine_family == "c4a"
  is_c4_family_standard = local.machine_family == "c4"

  # Machine family specific configurations
  # C4 and C4A families require hyperdisk-balanced disks
  # N2 family uses standard persistent disks
  machine_config = {
    disk_type = local.is_c4_family ? "hyperdisk-balanced" : "pd-standard"
    # Network interface count limits (if needed for future expansion)
    max_network_interfaces = local.is_c4_family ? 8 : 8  # Both support up to 8 interfaces
  }

  fortigate_machine_type = var.fortigate_machine_type
  fortigate_vm_image     = var.fortigate_vm_image


  fortigate_license_files = var.fortigate_license_files
  flex_tokens             = var.flex_tokens
  license_type            = var.license_type
  fgsp                  = var.fgsp

  #######################
  # Static IPs
  #######################

  compute_addresses = {
    "fgt1-static-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt1-static-ip-${random_string.string.result}"
      subnetwork   = null
      address      = null
      address_type = "EXTERNAL"
    }
    "fgt2-static-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt2-static-ip-${random_string.string.result}"
      subnetwork   = null
      address      = null
      address_type = "EXTERNAL"
    }
    "fgt1-trust-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt1-trust-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
    "fgt2-trust-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt2-trust-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
    "fgt1-untrust-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt1-untrust-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
    "fgt2-untrust-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt2-untrust-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
  }

  #######################
  # Compute Networks
  #######################

  compute_networks = {
    "untrust-vpc" = {
      region                  = local.region
      name                    = "${local.prefix}-untrust-vpc-${random_string.string.result}"
      auto_create_subnetworks = false
      routing_mode            = "REGIONAL"
    }
    "trust-vpc" = {
      region                  = local.region
      name                    = "${local.prefix}-trust-vpc-${random_string.string.result}"
      auto_create_subnetworks = false
      routing_mode            = "REGIONAL"
    }
  }
  #######################
  # Compute Subnets
  #######################

  compute_subnetworks = {
    "untrust-subnet-1" = {
      region        = local.region
      network       = google_compute_network.compute_network["untrust-vpc"].id
      name          = "${local.prefix}-untrust-subnet-${random_string.string.result}"
      ip_cidr_range = "10.15.0.0/24"
    }
    "trust-subnet-1" = {
      region        = local.region
      network       = google_compute_network.compute_network["trust-vpc"].id
      name          = "${local.prefix}-trust-subnet-${random_string.string.result}"
      ip_cidr_range = "10.15.1.0/24"
    }
  }

  #######################
  # Compute Firewalls
  #######################

  compute_firewalls = {
    "untrust-vpc-ingress" = {
      name               = format("%s-ingress", google_compute_network.compute_network["untrust-vpc"].name)
      network            = google_compute_network.compute_network["untrust-vpc"].name
      direction          = "INGRESS"
      source_ranges      = ["0.0.0.0/0"]
      destination_ranges = null
      allow = [{
        protocol = "all"
      }]
    }
    "trust-vpc-ingress" = {
      name               = format("%s-ingress", google_compute_network.compute_network["trust-vpc"].name)
      network            = google_compute_network.compute_network["trust-vpc"].name
      direction          = "INGRESS"
      source_ranges      = ["0.0.0.0/0"]
      destination_ranges = null
      allow = [{
        protocol = "all"
      }]
    }
  }

  #######################
  # Compute disks
  #######################

  compute_disks = {
    "fgt1-logdisk" = {
      name = "fgt1-logdisk-${random_string.string.result}"
      size = 30
      type = local.machine_config.disk_type
      zone = local.zone
    }
    "fgt2-logdisk" = {
      name = "fgt2-logdisk-${random_string.string.result}"
      size = 30
      type = local.machine_config.disk_type
      zone = local.zone2
    }
  }

  #######################
  # Compute instances
  #######################

  compute_instances = {
    fgt1_instance = {
      name         = "${local.prefix}-fgt1-${random_string.string.result}"
      zone         = local.zone
      machine_type = local.fortigate_machine_type

      can_ip_forward = "true"
      tags           = ["fgt"]

      boot_disk_initialize_params_image = local.fortigate_vm_image

      attached_disk = [{
        source = google_compute_disk.compute_disk["fgt1-logdisk"].name
      }]

      network_interface = [{
        network    = google_compute_network.compute_network["untrust-vpc"].name
        subnetwork = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].name
        network_ip = google_compute_address.compute_address["fgt1-untrust-ip"].address
        access_config = [{
          nat_ip = google_compute_address.compute_address["fgt1-static-ip"].address
        }]
        },
        {
          network       = google_compute_network.compute_network["trust-vpc"].name
          subnetwork    = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].name
          network_ip    = google_compute_address.compute_address["fgt1-trust-ip"].address
          access_config = []
      }]

      metadata = {
        user-data = local.rendered_templates["fgt1-template"]
      }
      service_account_scopes    = ["cloud-platform"]
      allow_stopping_for_update = true
    }

    fgt2_instance = {
      name         = "${local.prefix}-fgt2-${random_string.string.result}"
      zone         = local.zone2
      machine_type = local.fortigate_machine_type

      can_ip_forward = "true"
      tags           = ["fgt"]

      boot_disk_initialize_params_image = local.fortigate_vm_image

      attached_disk = [{
        source = google_compute_disk.compute_disk["fgt2-logdisk"].name
      }]

      network_interface = [{
        network    = google_compute_network.compute_network["untrust-vpc"].name
        subnetwork = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].name
        network_ip = google_compute_address.compute_address["fgt2-untrust-ip"].address
        access_config = [{
          nat_ip = google_compute_address.compute_address["fgt2-static-ip"].address
        }]
        },
        {
          network       = google_compute_network.compute_network["trust-vpc"].name
          subnetwork    = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].name
          network_ip    = google_compute_address.compute_address["fgt2-trust-ip"].address
          access_config = []
      }]

      metadata = {
        user-data = local.rendered_templates["fgt2-template"]
      }
      service_account_scopes    = ["cloud-platform"]
      allow_stopping_for_update = true
    }
  }

  #######################
  # Template Files
  #######################

  template_files = {
    "fgt1-template" = {
      fgt_name         = "fgt1"
      template_file    = "fgt.conf"
      admin_port       = var.admin_port
      fgt_password     = var.fgt_password
      healthcheck_port = var.healthcheck_port
      license_type     = var.license_type
      license_token    = local.flex_tokens[0] != "" ? local.flex_tokens[0] : null
      license_file     = local.fortigate_license_files["fgt1_instance"].name != null ? file(local.fortigate_license_files["fgt1_instance"].name) : null
      port1-ip         = google_compute_address.compute_address["fgt1-untrust-ip"].address
      port2-ip         = google_compute_address.compute_address["fgt1-trust-ip"].address
      ext_gw           = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].gateway_address
      int_gw           = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].gateway_address
      fgsp             = local.fgsp
      ha_index         = "1"
      peerip           = google_compute_address.compute_address["fgt2-trust-ip"].address
    }
    "fgt2-template" = {
      fgt_name         = "fgt2"
      template_file    = "fgt.conf"
      admin_port       = var.admin_port
      fgt_password     = var.fgt_password
      healthcheck_port = var.healthcheck_port
      license_type     = var.license_type
      license_token    = local.flex_tokens[1] != "" ? local.flex_tokens[1] : null
      license_file     = local.fortigate_license_files["fgt2_instance"].name != null ? file(local.fortigate_license_files["fgt2_instance"].name) : null
      port1-ip         = google_compute_address.compute_address["fgt2-untrust-ip"].address
      port2-ip         = google_compute_address.compute_address["fgt2-trust-ip"].address
      ext_gw           = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].gateway_address
      int_gw           = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].gateway_address
      fgsp             = local.fgsp
      ha_index         = "2"
      peerip           = google_compute_address.compute_address["fgt1-trust-ip"].address
    }
  }

}




