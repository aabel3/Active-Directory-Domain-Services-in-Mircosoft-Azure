# Troubleshooting

## Cannot connect through Bastion

**Symptoms:** "Connection Error" or "Target machine is unreachable".

**Fix, in order:**
1. Confirm the VM is running (not stopped or deallocated).
2. Confirm Bastion is deployed and running.
3. Confirm the VM is in `MST300-vnet1` or a peered network.
4. Wait 2-3 minutes after a VM restart.
5. Try a different browser or a private window.

## Bastion rejects the username

**Symptom:** "Username in domain\username format is not supported".

**Cause:** Azure Bastion does not accept `DOMAIN\user`.

| Use | Example |
|---|---|
| UPN format (recommended) | `<student-id>.admin@<student-id>.MST300.com` |
| Plain username on a domain-joined machine | `<student-id>` |
| Local account | `.\azureuser` or `azureuser` |
| **Not supported** | `DOMAIN\user`, `domain.com\user` |

## Cannot join the domain

**Symptoms:** "Domain not found" or "No logon servers available".

**Fix, in order:**
1. Check the VM's DNS server is the domain controller:
   ```
   PS> ipconfig /all
   ```
2. Check the domain resolves to the domain controller's IP:
   ```
   PS> nslookup <student-id>.MST300.com
   ```
3. Confirm peering shows **Connected** on both sides.
4. Restart the VM. Always restart after changing a VNet's DNS setting.
5. Confirm `dc-vm` is running and the AD DS services are started.

## Domain user cannot sign in

**Symptoms:** "Username or password is incorrect", or it works for the admin but not a standard user.

**Fix, in order:**
1. Confirm the user is in **Domain Users** and **Remote Desktop Users**.
2. Confirm the Group Policy settings **Allow log on locally** and **Allow log on through Remote Desktop Services** include Domain Users.
3. Force a policy refresh:
   ```
   PS> gpupdate /force
   ```
4. Reset the password in **Active Directory Users and Computers**, and untick "User must change password at next logon".
5. Confirm the account is not disabled or locked.

## Website not reachable

**Symptoms:** DNS fails or the connection times out for `http://webserver-vm.<student-id>.MST300.com`.

**Fix, in order:**
1. Check DNS from the client:
   ```
   PS> nslookup webserver-vm.<student-id>.MST300.com
   ```
2. Flush and re-register DNS:
   ```
   PS> ipconfig /flushdns
   PS> ipconfig /registerdns
   ```
3. On `webserver-vm`, confirm IIS is installed and `http://localhost` works.
4. Confirm the HTTP firewall rule is enabled:
   ```
   PS> Get-NetFirewallRule -DisplayName "*World Wide Web*"
   ```
5. On `dc-vm`, open DNS Manager and confirm the A record for `webserver-vm` has the correct IP.
6. Test the port from the client:
   ```
   PS> Test-NetConnection -ComputerName webserver-vm.<student-id>.MST300.com -Port 80
   ```

## VM crashes or runs out of memory

**Symptoms:** the VM is unresponsive, or the domain controller crashes during promotion.

**Fix:** stop the VM, open **Size** in the Azure Portal, choose a larger size such as `Standard_B2s` and start it again. `dc-vm` needs at least `Standard_B2s`.

## Peering is not working

**Symptoms:** VMs cannot reach each other or DNS fails between networks.

**Fix, in order:**
1. Confirm every peering link shows **Connected**, in both directions, for all three pairs.
2. Confirm no address spaces overlap. `MST300-vnet1` must be a /25 so it does not contain the ranges used by `vnet2` and `vnet3`.
3. If a link is stuck, delete it, wait 2 minutes and recreate it.
4. Check no network security group rule blocks VNet-to-VNet traffic. The default rules allow it.

## Password problems

1. **Local admin password:** in the Azure Portal, open the VM, select **Reset password**, enter a new one and select **Update**.
2. **Domain user password:** on `dc-vm`, open **Active Directory Users and Computers**, right-click the user, choose **Reset Password**, and untick "User must change password at next logon".
3. **Locked account:** in the user's **Properties → Account** tab, tick **Unlock account**.
