# Verification

Run these checks after the build is complete. The scripted version of tests 2 and 3 is [`scripts/verify-domain-services.ps1`](../scripts/verify-domain-services.ps1).

## Test 1: Domain user sign-in through Bastion

1. In the Azure Portal, open `client-vm` and select **Connect → Bastion**.
2. Sign in with the domain user in UPN format:
   - **Username:** `<student-id>@<student-id>.MST300.com`
   - **Password:** the domain user's password
3. The Windows 10 desktop should open. This proves the domain user can sign in and that Bastion reaches `MST300-vnet3` over peering.

## Test 2: Website through the FQDN

1. On `client-vm`, open Edge.
2. Browse to `http://webserver-vm.<student-id>.MST300.com`.
3. The IIS page loads and the browser tab title reads `<student-id>'s Windows Server`.

## Test 3: DNS and connectivity

On `client-vm`, in PowerShell:

```
PS> nslookup webserver-vm.<student-id>.MST300.com
Name:    webserver-vm.<student-id>.MST300.com
Address:  <webserver-private-ip>

PS> ping webserver-vm.<student-id>.MST300.com
PS> Test-NetConnection -ComputerName webserver-vm.<student-id>.MST300.com -Port 80
TcpTestSucceeded : True
```

## Test 4: Domain membership

On `dc-vm`, open **Active Directory Users and Computers**:

1. **Computers** should list `CLIENT-VM` and `WEBSERVER-VM`.
2. **Users** should list `<student-id>` and `<student-id>.admin`.

## Final Checklist

### Azure resources
- [ ] Resource group `MST300-project1-rg` exists
- [ ] Three VNets exist with the correct names
- [ ] `MST300-vnet1` has two subnets, including `AzureBastionSubnet`
- [ ] `MST300-vnet2` and `MST300-vnet3` each have one subnet
- [ ] No address spaces overlap, and all subnets come from your /24
- [ ] Azure Bastion is deployed and running
- [ ] All three VMs are created and running
- [ ] No VM has a public IP (only Bastion does)

### Domain
- [ ] Domain `<student-id>.MST300.com` exists
- [ ] Users `<student-id>` and `<student-id>.admin` exist
- [ ] `<student-id>.admin` is in Domain Admins and `<student-id>` is in Domain Users
- [ ] `webserver-vm` and `client-vm` are joined to the domain
- [ ] Both appear in the AD **Computers** container

### Networking
- [ ] All three VNets are peered (6 links) and every link shows **Connected**
- [ ] `MST300-vnet2` and `MST300-vnet3` use the domain controller as their DNS server
- [ ] DNS resolution from the client to the web server works

### IIS
- [ ] IIS is installed on `webserver-vm`
- [ ] A DNS A record exists for `webserver-vm`
- [ ] The default page title is `<student-id>'s Windows Server`
- [ ] The website loads by FQDN from `client-vm`

### Permissions
- [ ] Domain Users can "Allow log on locally"
- [ ] Domain Users can "Allow log on through Remote Desktop Services"
- [ ] Domain Users are in the Remote Desktop Users group
- [ ] A standard domain user (not only the admin) can sign in to the VMs
