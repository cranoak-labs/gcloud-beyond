# Shared Network 

Part of the **Cranoaklabs Platform Engineering Series**  
🔗 https://cranoaklabs.org


## Index

- [OCI Networking Pricing](#oci-pricing-approximate)
- [OCI CLI and Terraform Setup]()

---

## OCI Pricing (Approximate)

**These are guidelines and may not be accurate. Always check OCI pricing.**

VCN itself is free — but everything attached to it is not.

> Important: Creating more than one VCN introduces cost through:

#### OCI pricing changes.  Do not assume this document to be current

### Gateways (billable or quota‑limited)

- **Internet Gateway (IGW)** — free (one per VCN)
- **NAT Gateway** — billed per GB
- **Service Gateway** — free (one per VCN)
- **DRG (Dynamic Routing Gateway)** — billed per hour
- **DRG attachments** — billed per attachment

---

## Component Cost Mapping

| Component                        | Cost Type                         | Notes                                               |
| -------------------------------- | --------------------------------- | --------------------------------------------------- |
| **VCN**                    | Free                              | Indirect cost via attached resources.               |
| **Subnets**                | Free                              | More subnets → more routing + NSG complexity.      |
| **Route Tables**           | Free                              | Operational overhead increases with rule count.     |
| **Internet Gateway (IGW)** | Free                              | Outbound internet traffic billed normally.          |
| **NAT Gateway**            | **Billed per GB**           | Major cost driver for private node outbound.        |
| **Service Gateway**        | Free                              | Traffic may incur service‑specific costs.          |
| **OCI Load Balancer**      | **Hourly + per GB**         | Shared LB reduces duplication.                      |
| **NSGs**                   | Free                              | Complexity cost: more NSGs → more rule management. |
| **Security Lists**         | Free                              | Stateless baseline rules.                           |
| **DHCP Options**           | Free                              | Configuration only.                                 |
| **Dynamic Groups**         | Free                              | IAM complexity cost.                                |
| **IAM Policies**           | Free                              | Governance overhead.                                |
| **Compute Instances**      | **OCPU + Memory + Storage** | Network design affects public/private placement.    |

---

## OCI CLI Setup

- [OCI Sign Up](https://docs.oracle.com/en/learn/get-started-with-oci-and-oci-console/index.html)
- [Install and Configure OCI CLI](https://docs.oracle.com/en-us/iaas/private-cloud-appliance/pca/installing-the-oci-cli.htm)
- [Install Opentofu]()
