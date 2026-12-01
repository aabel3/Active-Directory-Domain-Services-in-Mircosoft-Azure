# Setup Guide

Full Azure Portal walkthrough, in build order. Replace `<student-id>` with your own identifier, and use your own address space wherever the examples show `131.131.131.0/24`. Every VM uses the local administrator account `azureuser`; choose a strong password and keep it somewhere safe.

| Part | Topic |
|---|---|
| 1 | [Resource group](#part-1-resource-group) |
| 2 | [Virtual networks](#part-2-virtual-networks) |
| 3 | [Azure Bastion](#part-3-azure-bastion) |
| 4 | [Domain controller VM](#part-4-domain-controller-vm) |
| 5 | [Active Directory Domain Services](#part-5-active-directory-domain-services) |
| 6 | [Web server VM](#part-6-web-server-vm) |
| 7 | [Client VM](#part-7-client-vm) |
| 8 | [VNet peering](#part-8-vnet-peering) |
| 9 | [DNS settings and domain join](#part-9-dns-settings-and-domain-join) |
| 10 | [IIS configuration](#part-10-iis-configuration) |
| 11 | [DNS resolution test](#part-11-dns-resolution-test) |
| 12 | [User permissions](#part-12-user-permissions) |
| 13 | [Testing](#part-13-testing) |

Steps that have a PowerShell equivalent show it as an optional alternative to the GUI.

> **Bastion sign-in format:** Azure Bastion does not accept `DOMAIN\user`. Once the domain exists, sign in with the UPN form, for example `<student-id>.admin@<student-id>.MST300.com`.

---

## Part 1: Resource Group

1. Sign in to the [Azure Portal](https://portal.azure.com).
2. Open **Resource groups** and select **+ Create**.
3. Enter the settings below, then select **Review + create → Create**.

| Setting | Value |
|---|---|
| Subscription | Azure for Students |
| Resource group | `MST300-project1-rg` |
| Region | (US) East US |

---

## Part 2: Virtual Networks

Split your /24 into four /26 ranges. `MST300-vnet1` takes the first /25 so it can hold the first two /26 subnets; `MST300-vnet2` and `MST300-vnet3` take the other two.

| Component | Address | CIDR | Notes |
|---|---|---|---|
| `MST300-vnet1` | x.x.x.0 | /25 | covers the two subnets below |
| `vnet1-subnet1` | x.x.x.0 | /26 | domain controller |
| `AzureBastionSubnet` | x.x.x.64 | /26 | Bastion only |
| `MST300-vnet2` / `vnet2-subnet1` | x.x.x.128 | /26 | web server |
| `MST300-vnet3` / `vnet3-subnet1` | x.x.x.192 | /26 | client |

> The address spaces must not overlap, or peering fails. Do not give `MST300-vnet1` the whole /24.

### 2.1 `MST300-vnet1`

1. Search for **Virtual Networks** and select **+ Create**.
2. On **Basics**: resource group `MST300-project1-rg`, name `MST300-vnet1`, region East US.
3. On **IP Addresses**: set the IPv4 address space to your first /25 (example `131.131.131.0/25`) and **delete the default subnet**.
4. Add two subnets:

| Subnet name | Range (example) |
|---|---|
| `vnet1-subnet1` | `131.131.131.0/26` |
| `AzureBastionSubnet` | `131.131.131.64/26` |

   > The Bastion subnet name must be exactly `AzureBastionSubnet`, with that capitalisation and no spaces.

5. Select **Review + create → Create**.

### 2.2 `MST300-vnet2` and `MST300-vnet3`

Create each VNet the same way, deleting the default subnet and adding one subnet that matches the VNet's address space.

| VNet | Address space (example) | Subnet |
|---|---|---|
| `MST300-vnet2` | `131.131.131.128/26` | `vnet2-subnet1` (`131.131.131.128/26`) |
| `MST300-vnet3` | `131.131.131.192/26` | `vnet3-subnet1` (`131.131.131.192/26`) |

Expected layout:

```
MST300-vnet1 (131.131.131.0/25)
├── vnet1-subnet1       (131.131.131.0/26)    domain controller
└── AzureBastionSubnet  (131.131.131.64/26)   Bastion

MST300-vnet2 (131.131.131.128/26)
└── vnet2-subnet1       (131.131.131.128/26)  web server

MST300-vnet3 (131.131.131.192/26)
└── vnet3-subnet1       (131.131.131.192/26)  client
```

---

## Part 3: Azure Bastion

Azure Bastion gives RDP access over TLS without exposing VMs to the internet.

> **Start this early:** deployment takes 10-15 minutes.
> **Cost:** Bastion cannot be stopped and bills continuously. Delete it when you finish.

1. Search for **Bastions** and select **+ Create**.
2. Enter the settings below, then select **Review + create → Create**.

| Setting | Value |
|---|---|
| Resource group | `MST300-project1-rg` |
| Name | `MST300-BastionHost` |
| Region | East US (must match the VNet) |
| Tier | Basic |
| Virtual network | `MST300-vnet1` |
| Subnet | `AzureBastionSubnet` |
| Public IP | Create new: `MST300-BastionIP`, Standard SKU, Static |

---

## Part 4: Domain Controller VM

1. Search for **Virtual machines** and select **+ Create → Azure virtual machine**.
2. **Basics:**

| Setting | Value |
|---|---|
| Resource group | `MST300-project1-rg` |
| Name | `dc-vm` |
| Region | East US |
| Availability options | No infrastructure redundancy required |
| Security type | Standard |
| Image | Windows Server 2019 Datacenter - Gen2 |
| Size | **Standard_B2s** (a B1s may crash during promotion) |
| Username | `azureuser` |
| Public inbound ports | None |
| Licensing | Tick "I confirm I have an eligible Windows Server license" |

3. **Disks:** OS disk type **Standard HDD**.
4. **Networking:** virtual network `MST300-vnet1`, subnet `vnet1-subnet1`, public IP **None**, NIC network security group **Basic**.
5. Select **Review + create → Create** and wait 3-5 minutes.

---

## Part 5: Active Directory Domain Services

### 5.1 Install the AD DS role

1. Open `dc-vm` and select **Connect → Bastion** (`azureuser` and your password).
2. In **Server Manager**, select **Add roles and features** and keep the defaults: Role-based installation, select `dc-vm`.
3. On **Server Roles**, tick **Active Directory Domain Services**, accept **Add Features**, and keep the defaults through to **Install** (5-10 minutes).

PowerShell alternative:

```
PS> Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
```

### 5.2 Promote to a domain controller

1. In Server Manager, select the yellow flag and choose **Promote this server to a domain controller**.
2. Enter the settings below and keep the defaults for **Paths**.

| Page | Setting |
|---|---|
| Deployment Configuration | **Add a new forest**, root domain `<student-id>.MST300.com` |
| Domain Controller Options | Forest and domain functional level **Windows Server 2016**; tick **DNS server** and **Global Catalog**; set a DSRM password and save it |
| DNS Options | Ignore the DNS delegation warning |
| Additional Options | NetBIOS name auto-populates |
| Prerequisites Check | Yellow warnings are fine; red errors must be fixed |

3. Select **Install**. This takes 10-15 minutes and the VM restarts by itself.

PowerShell alternative:

```
PS> Install-ADDSForest -DomainName "<student-id>.MST300.com" `
      -ForestMode WinThreshold -DomainMode WinThreshold -InstallDns `
      -SafeModeAdministratorPassword (Read-Host -AsSecureString "DSRM password")
```

### 5.3 Create the domain users

1. Wait 2-3 minutes after the restart, then reconnect through Bastion with **`azureuser@<student-id>.MST300.com`** (UPN format) and your VM password.
2. Open **Server Manager → Tools → Active Directory Users and Computers** and expand your domain.
3. Right-click **Users → New → User** and create both accounts. Untick "User must change password at next logon" and tick "Password never expires" for each.

| Account | First / last name | User logon name | Extra step |
|---|---|---|---|
| Domain admin | `<student-id>` / `admin` | `<student-id>.admin` | Properties → **Member Of** → add **Domain Admins** |
| Domain user | `<student-id>` | `<student-id>` | None (members of Domain Users by default) |

PowerShell alternative:

```
PS> $pw = Read-Host -AsSecureString "Password"
PS> New-ADUser -Name "<student-id> admin" -SamAccountName "<student-id>.admin" `
      -UserPrincipalName "<student-id>.admin@<student-id>.MST300.com" `
      -AccountPassword $pw -PasswordNeverExpires $true -Enabled $true
PS> Add-ADGroupMember -Identity "Domain Admins" -Members "<student-id>.admin"
PS> New-ADUser -Name "<student-id>" -SamAccountName "<student-id>" `
      -UserPrincipalName "<student-id>@<student-id>.MST300.com" `
      -AccountPassword $pw -PasswordNeverExpires $true -Enabled $true
```

---

## Part 6: Web Server VM

1. Select **Virtual machines → + Create**.
2. Enter the settings below.

| Setting | Value |
|---|---|
| Resource group / region | `MST300-project1-rg` / East US |
| Name | `webserver-vm` |
| Image | Windows Server 2019 Datacenter - Gen2 |
| Size | Standard_B1s (larger if IIS is sluggish) |
| Username | `azureuser` |
| Public inbound ports | None |
| OS disk type | Standard HDD |
| Virtual network / subnet | `MST300-vnet2` / `vnet2-subnet1` |
| Public IP | None |

3. Select **Review + create → Create**.

---

## Part 7: Client VM

1. Select **Virtual machines → + Create**.
2. Enter the settings below.

| Setting | Value |
|---|---|
| Resource group / region | `MST300-project1-rg` / East US |
| Name | `client-vm` |
| Image | Windows 10 Pro, 22H2 - Gen2 (or the latest available) |
| Size | Standard_B1s (larger if needed) |
| Username | `azureuser` |
| Licensing | Tick the Windows client licence box |
| Public inbound ports | None |
| OS disk type | Standard HDD |
| Virtual network / subnet | `MST300-vnet3` / `vnet3-subnet1` |
| Public IP | None |

3. Select **Review + create → Create**.

---

## Part 8: VNet Peering

Peering is not transitive, so peer every pair directly. Each pair creates a link in both directions (6 links in total). Leave all settings other than the names and remote network at their defaults.

| Start from | Peering link name (this VNet) | Peering link name (remote VNet) | Remote virtual network |
|---|---|---|---|
| `MST300-vnet1` | `vnet1-to-vnet2` | `vnet2-to-vnet1` | `MST300-vnet2` |
| `MST300-vnet1` | `vnet1-to-vnet3` | `vnet3-to-vnet1` | `MST300-vnet3` |
| `MST300-vnet2` | `vnet2-to-vnet3` | `vnet3-to-vnet2` | `MST300-vnet3` |

For each row: open the starting VNet → **Peerings** → **+ Add**, enter the values and select **Add**. Wait until every link shows **Connected**.

---

## Part 9: DNS Settings and Domain Join

VMs must use the domain controller as their DNS server before they can find the domain.

### 9.1 Point the VNets at the domain controller

1. Open `dc-vm` → **Networking** and note its **private IP** (for example `131.131.131.4`).
2. For each of `MST300-vnet2` and `MST300-vnet3`, open **DNS servers**, select **Custom**, enter the domain controller IP and **Save**.
3. Restart `webserver-vm` and `client-vm` so they pick up the new DNS server.

### 9.2 Join `webserver-vm` to the domain

1. Connect to `webserver-vm` through Bastion as `azureuser`.
2. In PowerShell (as Administrator), check DNS:

```
PS> ipconfig /all
(DNS Servers should show the domain controller IP)
PS> nslookup <student-id>.MST300.com
(should return the domain controller IP)
```

3. Join the domain: right-click **This PC → Properties → Advanced system settings → Computer Name → Change**, select **Domain**, enter `<student-id>.MST300.com` and sign in as `<student-id>.admin`.
4. When you see the "Welcome to the domain" message, select **OK** and **Restart Now**.

PowerShell alternative:

```
PS> Add-Computer -DomainName "<student-id>.MST300.com" -Credential (Get-Credential) -Restart
```

### 9.3 Join `client-vm` to the domain

Repeat Part 9.2 on `client-vm`: connect through Bastion, verify DNS, join the domain and restart.

---

## Part 10: IIS Configuration

### 10.1 Install the Web Server role

1. Connect to `webserver-vm` through Bastion as `<student-id>.admin@<student-id>.MST300.com`.
2. In Server Manager, select **Add roles and features**, tick **Web Server (IIS)**, accept **Add Features**, keep the defaults and select **Install** (3-5 minutes).

PowerShell alternative:

```
PS> Install-WindowsFeature -Name Web-Server -IncludeManagementTools
```

### 10.2 Create a DNS record for the web server

1. Connect to `dc-vm` through Bastion with the domain admin account.
2. Open **Server Manager → Tools → DNS**, expand **Forward Lookup Zones** and select your domain.
3. Right-click → **New Host (A or AAAA)** and enter:

| Setting | Value |
|---|---|
| Name | `webserver-vm` |
| IP address | the private IP of `webserver-vm` (from the Azure Portal) |
| Create associated pointer (PTR) record | Optional |

4. Select **Add Host → OK → Done**.

PowerShell alternative:

```
PS> Add-DnsServerResourceRecordA -Name "webserver-vm" -ZoneName "<student-id>.MST300.com" -IPv4Address "<webserver-private-ip>"
```

### 10.3 Customise the default page title

1. On `webserver-vm`, open `C:\inetpub\wwwroot\iisstart.htm` in Notepad.
2. Find `<title>IIS Windows Server</title>` and replace it with `<title><student-id>'s Windows Server</title>`.
3. Save the file.

PowerShell alternative:

```
PS> $id = "<student-id>"
PS> $f  = "C:\inetpub\wwwroot\iisstart.htm"
PS> (Get-Content $f) -replace '<title>IIS Windows Server</title>', "<title>$id's Windows Server</title>" | Set-Content $f
```

---

## Part 11: DNS Resolution Test

1. Connect to `client-vm` through Bastion as `<student-id>.admin@<student-id>.MST300.com`.
2. In PowerShell:

```
PS> nslookup webserver-vm.<student-id>.MST300.com
Name:    webserver-vm.<student-id>.MST300.com
Address:  <webserver-private-ip>
```

If it fails, flush and re-register DNS:

```
PS> ipconfig /flushdns
PS> ipconfig /registerdns
```

---

## Part 12: User Permissions

Allow standard domain users to sign in through Bastion.

### 12.1 Group Policy

1. On `dc-vm`, open **Server Manager → Tools → Group Policy Management**.
2. Expand **Forest → Domains → your domain**, right-click **Default Domain Policy** and select **Edit**.
3. Go to **Computer Configuration → Policies → Windows Settings → Security Settings → Local Policies → User Rights Assignment**.
4. Configure both settings, ticking **Define these policy settings** and using **Add User or Group**:

| Policy | Add |
|---|---|
| Allow log on locally | `Domain Users` |
| Allow log on through Remote Desktop Services | `Domain Users` and `Remote Desktop Users` |

5. Close the Group Policy editor.

### 12.2 Remote Desktop Users group

1. Open **Active Directory Users and Computers** and expand your domain.
2. Select **Builtin**, then double-click **Remote Desktop Users**.
3. On the **Members** tab, select **Add**, enter `Domain Users`, then **Check Names → OK → OK**.

### 12.3 Apply the policy

Run this on `dc-vm`, `webserver-vm` and `client-vm`, then restart all three VMs:

```
PS> gpupdate /force
```

> This is a lab shortcut. In production, grant these rights to a specific security group instead of all Domain Users.

---

## Part 13: Testing

Follow [verification.md](verification.md) to confirm sign-in, website access, DNS and domain membership, or run [`scripts/verify-domain-services.ps1`](../scripts/verify-domain-services.ps1) on `client-vm`.
