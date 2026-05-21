# GCP Active/Active dual zone FortiGate POC (No Load Balancers)

## Architecture

This deployment creates a simplified dual-zone FortiGate architecture without load balancers:

- **Two FortiGate instances** deployed across two availability zones
- **Two VPCs**: Untrust (external) and Trust (internal)
- **Direct access**: Each FortiGate has its own public IP for management and traffic
- **Cloud NAT**: Provides outbound internet connectivity from the untrust network
- **Optional FGSP**: FortiGate Session Life Support Protocol for session synchronization

### What's NOT included (compared to typical HA deployments):
- No internal load balancer (ILB)
- No external load balancer (ELB)
- No instance groups or backend services
- No health checks
- No automatic failover via load balancer

This is suitable for testing, development, or scenarios where traffic distribution is handled externally.

## How do you run these?

1. Log into GCP console and open a cloud shell.
1. Use `git clone https://github.com/fortidg/gcp-fgt-a_a.git` to clone this repo.
1. Open `terraform.tfvars.example`, change the name to 'terraform.tfvars' and update the required variables (project, region, zone, zone2, prefix, fortigate_vm_image, fortigate_machine_type)   
1. Run `terraform get`.
1. Run `terraform init`.
1. Run `terraform plan`.
1. If the plan looks good, run `terraform apply`.

## Licensing

There are three options for licensing the FortiGate VMs:

**"flex"** (default) - Set license_type to "flex" and add two unused FortiFlex tokens to the "flex_tokens" variable. Ensure you are using the BYOL FortiGate image. For example:

```hcl
flex_tokens = ["C5095E394QAZ3E640112", "DC65640C2QAZDD9CBC76"]
```

**"byol"** - Set license_type to "byol" and copy two valid FortiGate licenses into the local directory. Ensure you are using the BYOL FortiGate image. Update terraform.tfvars with the names of the licenses. For example:

```hcl
fortigate_license_files = {
  fgt1_instance = { name = "license1.lic" }
  fgt2_instance = { name = "license2.lic" }
}
```

**"payg"** - Set license_type to "payg" and ensure that you are using the PAYG FortiGate image.

## Management Access

FortiGates can be managed by navigating to `https://<fortigate-public-ip>:8443` in your browser. The public IP addresses for both FortiGates will be displayed in the Terraform outputs after running `apply`:

- `fgt1_ip` - Management URL for FortiGate 1
- `fgt2_ip` - Management URL for FortiGate 2
- `fgt_username` - Admin username (default: admin)
- `fgt_password` - Admin password

## Deployment Options

### Single Zone Deployment
If you wish to deploy both FortiGates in the same zone, set "zone" and "zone2" to the same value in terraform.tfvars.

### FGSP (FortiGate Session Life Support Protocol)

By default, FGSP is disabled. FGSP allows session synchronization between FortiGates without requiring a dedicated HA management interface.

To enable FGSP, set the **fgsp** variable to "true" in the terraform.tfvars file:

```hcl
fgsp = "true"
```

More information: https://docs.fortinet.com/document/fortigate/7.6.2/administration-guide/668583/fgsp