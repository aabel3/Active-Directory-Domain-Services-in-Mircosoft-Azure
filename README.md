# Active Directory Domain Services in Microsoft Azure

A hands-on **Microsoft Azure** project that builds a small enterprise identity environment. A **Windows Server 2019 domain controller** runs **Active Directory Domain Services (AD DS)** and DNS, while an **IIS web server** and a **Windows 10 client** live in separate virtual networks and join the domain over **VNet peering**. No VM has a public IP; administration goes through **Azure Bastion**.

![Platform](https://img.shields.io/badge/Platform-Microsoft%20Azure-0078D4)
![Identity](https://img.shields.io/badge/Identity-Active%20Directory%20Domain%20Services-5C2D91)
![Networking](https://img.shields.io/badge/Networking-3%20VNets%20%7C%20Peering%20%7C%20Bastion-2E7D32)

**Last updated:** Novemeber 20th, 2026

---

## 📚 Project Objectives

- Design and deploy a three-VNet Azure architecture with non-overlapping address spaces
- Reach private VMs securely with Azure Bastion (no public IPs on any VM)
- Promote a Windows Server 2019 VM to a domain controller with AD DS, DNS and Global Catalog
- Create domain users and administrators and manage them in Active Directory
- Join a web server and a client to the domain across peered networks
- Point each VNet at the domain controller for DNS so domain lookups work
- Publish an IIS site and reach it from the client by its fully qualified domain name (FQDN)
- Let domain users sign in to the VMs through Group Policy

---

## 🗺️ Network Topology

[![Network topology](docs/images/topology.svg)](docs/images/topology.svg)

---

## 📂 Repository Layout

```
Active-Directory-Domain-Services-in-Microsoft-Azure/
├── README.md
├── .gitignore
├── demo/
│   └── active-directory-azure-demo.mp4   # walkthrough recording
├── docs/
│   ├── images/topology.svg
│   ├── topology.md                       # resources, subnets, domain, peering tables
│   ├── setup.md                          # full portal walkthrough (Parts 1-13)
│   ├── verification.md                   # tests and final checklist
│   └── troubleshooting.md
└── scripts/
    └── verify-domain-services.ps1        # client-side check, run on client-vm
```

---

## 🧰 Requirements

- An Azure subscription with permission to create networking and compute resources
- A /24 address block to split into four /26 ranges (the docs use `131.131.131.0/24` as an example)
- Quota for one `Standard_B2s` VM, two `Standard_B1s` VMs and one Azure Bastion host
- A browser for the Azure Portal; no local tooling is required
- A PowerShell session on `client-vm` for the optional verification script

---

## ⚙️ Setup

The full click-by-click walkthrough is in [docs/setup.md](docs/setup.md). The build order is:

1. **Resource group:** create `MST300-project1-rg` in East US.
2. **Virtual networks:** create `MST300-vnet1` (domain controller + Bastion), `MST300-vnet2` (web server) and `MST300-vnet3` (client) with non-overlapping ranges.
3. **Azure Bastion:** deploy `MST300-BastionHost` into `AzureBastionSubnet` first, because it takes 10-15 minutes.
4. **Domain controller VM:** create `dc-vm` (Windows Server 2019, `Standard_B2s`) in `vnet1-subnet1`.
5. **Active Directory:** install the AD DS role, promote `dc-vm` to a new forest and create the domain admin and domain user:

   ```
   PS> Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
   PS> Install-ADDSForest -DomainName "<student-id>.MST300.com" -InstallDns
   ```

6. **Web server and client VMs:** create `webserver-vm` in `MST300-vnet2` and `client-vm` in `MST300-vnet3`, both with no public IP.
7. **VNet peering:** peer all three VNets with each other (6 peering links in total).
8. **DNS and domain join:** set `MST300-vnet2` and `MST300-vnet3` to use the domain controller's private IP as their DNS server, restart the VMs, then join both to the domain.
9. **IIS:** install the Web Server role on `webserver-vm`, add an A record for it in the domain's DNS zone and customise the default page title.
10. **Permissions:** use Group Policy and the Remote Desktop Users group so domain users can sign in.

---

## 🖥️ Configuration

Key settings (the complete tables are in [docs/topology.md](docs/topology.md)):

| VM | OS | Role | VNet / subnet |
|---|---|---|---|
| `dc-vm` | Windows Server 2019 | Domain controller (AD DS, DNS, Global Catalog) | `MST300-vnet1` / `vnet1-subnet1` |
| `webserver-vm` | Windows Server 2019 | IIS web server | `MST300-vnet2` / `vnet2-subnet1` |
| `client-vm` | Windows 10 Pro | Client workstation | `MST300-vnet3` / `vnet3-subnet1` |

| Item | Value |
|---|---|
| Domain | `<student-id>.MST300.com` (new forest, functional level Windows Server 2016) |
| Accounts | `<student-id>.admin` (Domain Admins) and `<student-id>` (Domain Users) |
| DNS for `vnet2` and `vnet3` | Custom, pointing to the private IP of `dc-vm` |
| Peering | `vnet1 ↔ vnet2`, `vnet1 ↔ vnet3`, `vnet2 ↔ vnet3`, all **Connected** |
| Web page | `http://webserver-vm.<student-id>.MST300.com` |

---

## ✅ Usage & Verification

**On `client-vm` (connect through Azure Bastion with the domain user in UPN format):**

```
Username: <student-id>@<student-id>.MST300.com
```

```
PS> nslookup webserver-vm.<student-id>.MST300.com
Name:    webserver-vm.<student-id>.MST300.com
Address:  <webserver-private-ip>

PS> Test-NetConnection -ComputerName webserver-vm.<student-id>.MST300.com -Port 80
TcpTestSucceeded : True
```

Open `http://webserver-vm.<student-id>.MST300.com` in a browser. The page loads and the tab title reads `<student-id>'s Windows Server`.

Or run the scripted check:

```
PS> .\verify-domain-services.ps1 <student-id>.MST300.com
Result: 6 passed, 0 failed
```

**On `dc-vm`:** open **Active Directory Users and Computers** and confirm the two users plus `CLIENT-VM` and `WEBSERVER-VM` under **Computers**. The full checklist is in [docs/verification.md](docs/verification.md).

---

## 🔍 How It Works

1. **Identity** – `dc-vm` is the only domain controller. It hosts AD DS, DNS and the Global Catalog for the forest `<student-id>.MST300.com`.
2. **Segmentation** – each tier sits in its own VNet. Peering is not transitive, so all three pairs are peered explicitly, giving 6 peering links.
3. **DNS** – `vnet2` and `vnet3` use the domain controller as their DNS server, so the VMs there can locate the domain through its DNS records. VMs must be restarted after the DNS change to pick it up.
4. **Domain join** – with DNS pointing at `dc-vm`, `webserver-vm` and `client-vm` find the domain, authenticate as a domain admin and join it.
5. **Name resolution for the site** – an A record for `webserver-vm` in the domain's DNS zone lets the client reach the web server by FQDN instead of IP.
6. **Permissions** – a Group Policy setting and the Remote Desktop Users group allow standard domain users to sign in locally and over Remote Desktop.
7. **Secure access** – no VM has a public IP. Administrators connect through Azure Bastion over TLS, using the `user@domain` (UPN) format, because Bastion does not accept `DOMAIN\user`.

---

## 🎬 Demo

A recorded walkthrough of the finished environment is in [demo/active-directory-azure-demo.mp4](demo/active-directory-azure-demo.mp4).

---

## 💰 Cost & Cleanup

- **Azure Bastion cannot be stopped** and bills continuously. Delete it as soon as a session ends.
- Deleting the resource group `MST300-project1-rg` removes every resource in this project in one step.
- Stop (deallocate) the VMs between sessions.

---

## 🔐 Security Notes

This is a lab build. A few settings are deliberate shortcuts and should not be copied into production:

- The same password is reused across VMs, and domain accounts are set to never expire.
- **Domain Users** is granted local and Remote Desktop sign-in through the Default Domain Policy, which applies to every domain-joined machine. In production, scope this to a security group or OU.
- Only one domain controller is deployed, so there is no redundancy for AD DS or DNS.

---

## 📖 References

- [Azure Bastion documentation](https://learn.microsoft.com/en-us/azure/bastion/)
- [Azure Virtual Network documentation](https://learn.microsoft.com/en-us/azure/virtual-network/)
- [Virtual network peering](https://learn.microsoft.com/en-us/azure/virtual-network/virtual-network-peering-overview)
- [Windows Server documentation (AD DS)](https://learn.microsoft.com/en-us/windows-server/)
- [Azure Virtual Machines](https://learn.microsoft.com/en-us/azure/virtual-machines/)
