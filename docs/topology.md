# Network Topology

Reference tables for every resource in the project. The diagram is in [images/topology.svg](images/topology.svg).

## Resource Hierarchy

```
MST300-project1-rg
├── MST300-vnet1 (domain controller network)
│   ├── vnet1-subnet1        dc-vm
│   └── AzureBastionSubnet   MST300-BastionHost
├── MST300-vnet2 (web server network)
│   └── vnet2-subnet1        webserver-vm
└── MST300-vnet3 (client network)
    └── vnet3-subnet1        client-vm
```

All three VNets are peered with each other. None of the VMs has a public IP address; the Bastion host is the only resource with one.

## Virtual Machines

| VM | OS | Purpose | VNet | Size |
|---|---|---|---|---|
| `dc-vm` | Windows Server 2019 Datacenter | Domain controller (AD DS, DNS, Global Catalog) | `MST300-vnet1` | Standard_B2s |
| `webserver-vm` | Windows Server 2019 Datacenter | IIS web server | `MST300-vnet2` | Standard_B1s or larger |
| `client-vm` | Windows 10 Pro | Client workstation | `MST300-vnet3` | Standard_B1s or larger |

`dc-vm` needs at least `Standard_B2s` (2 vCPU, 4 GB RAM); a `B1s` can crash during domain controller promotion.

## Domain Configuration

| Item | Value |
|---|---|
| Domain name | `<student-id>.MST300.com` |
| Forest / domain functional level | Windows Server 2016 |
| Roles on `dc-vm` | AD DS, DNS server, Global Catalog |
| Domain admin | `<student-id>.admin` (member of Domain Admins) |
| Domain user | `<student-id>` (member of Domain Users) |
| Joined computers | `WEBSERVER-VM`, `CLIENT-VM` |
| DNS A record | `webserver-vm` → web server private IP |
| Site URL | `http://webserver-vm.<student-id>.MST300.com` |

## Subnet Plan

`MST300-vnet1` uses the first /25 of the assigned /24 and holds two /26 subnets. `MST300-vnet2` and `MST300-vnet3` each use one of the remaining /26 ranges. No address space may overlap, or peering fails.

| Component | Network | Usable range | Broadcast | CIDR | Hosts |
|---|---|---|---|---|---|
| `MST300-vnet1` | x.x.x.0 | x.x.x.1 – x.x.x.126 | x.x.x.127 | /25 | 126 |
| `vnet1-subnet1` | x.x.x.0 | x.x.x.1 – x.x.x.62 | x.x.x.63 | /26 | 62 |
| `AzureBastionSubnet` | x.x.x.64 | x.x.x.65 – x.x.x.126 | x.x.x.127 | /26 | 62 |
| `MST300-vnet2` / `vnet2-subnet1` | x.x.x.128 | x.x.x.129 – x.x.x.190 | x.x.x.191 | /26 | 62 |
| `MST300-vnet3` / `vnet3-subnet1` | x.x.x.192 | x.x.x.193 – x.x.x.254 | x.x.x.255 | /26 | 62 |

Azure reserves the first four addresses in each subnet, so the first VM in `vnet1-subnet1` normally gets `x.x.x.4`.

### Worked Example (`131.131.131.0/24`)

| Purpose | Address space / subnet | Range | VNet |
|---|---|---|---|
| Domain controller | `131.131.131.0/26` | 131.131.131.1 – 131.131.131.62 | `MST300-vnet1` |
| Azure Bastion | `131.131.131.64/26` | 131.131.131.65 – 131.131.131.126 | `MST300-vnet1` |
| Web server | `131.131.131.128/26` | 131.131.131.129 – 131.131.131.190 | `MST300-vnet2` |
| Client | `131.131.131.192/26` | 131.131.131.193 – 131.131.131.254 | `MST300-vnet3` |

## VNet Peering

Peering is not transitive, so each pair is peered directly. Each pair creates one link in each direction, giving 6 links in total.

| Pair | Link names | Status |
|---|---|---|
| `vnet1` ↔ `vnet2` | `vnet1-to-vnet2`, `vnet2-to-vnet1` | Connected |
| `vnet1` ↔ `vnet3` | `vnet1-to-vnet3`, `vnet3-to-vnet1` | Connected |
| `vnet2` ↔ `vnet3` | `vnet2-to-vnet3`, `vnet3-to-vnet2` | Connected |

## DNS Settings

| VNet | DNS servers |
|---|---|
| `MST300-vnet1` | Azure-provided (default) |
| `MST300-vnet2` | Custom: private IP of `dc-vm` |
| `MST300-vnet3` | Custom: private IP of `dc-vm` |
