# Active Directory Home Lab — Building a Domain and Catching an Attack

This is a home lab I built from scratch to learn how Active Directory works and how to catch an attack against it. I set up a small Windows domain, filled it with users and groups like a real company, locked it down with Group Policy, then attacked it from Kali Linux and found the attack afterward in the Windows Security logs and in Wireshark.

Everything runs in VirtualBox on my laptop, on an isolated network, so nothing touches anything real.

## The setup

| Machine | What it is | OS | IP |
|---|---|---|---|
| DC101 | Domain controller + DNS | Windows Server 2022 | 10.0.5.10 |
| CLIENT101 | A normal work PC on the domain | Windows 11 Enterprise | DHCP |
| Kali | The attacker | Kali Linux | DHCP |

---

## Part 1 — Building the lab

First I made a private network in VirtualBox so all three machines can see each other but nothing leaks out to my real network.

![The lab network](screenshots/01-natnetwork-created.png)

All three VMs on that network:

![The VMs in VirtualBox](screenshots/02-virtualbox-vms.png)

The domain controller and the client, sized and set up:

![Domain controller VM settings](screenshots/03-dc-vm-settings.png)

![Client VM settings](screenshots/04-client-vm-settings.png)

**The domain controller.** I gave the server a fixed IP (10.0.5.10) and pointed its DNS at itself, since it's going to be the DNS server for the whole domain.

![Static IP on the DC](screenshots/05-dc-static-ip.png)

![Confirming the settings](screenshots/06-dc-ipconfig.png)

Then I promoted it to a domain controller and created a new domain called `lab.local`:

![Promoting to a domain controller](screenshots/07-adds-promotion.png)

![The domain is up](screenshots/08-domain-verified.png)

**Users and groups.** I built a fake company inside the domain — IT, HR, and Sales — each with its own users and a security group. I used PowerShell for this (see `scripts/create-users.ps1`).

![IT department](screenshots/09-users-it.png)

![HR department](screenshots/10-users-hr.png)

![Sales department](screenshots/11-users-sales.png)

**Joining the client.** I joined the Windows 11 machine to the domain and logged in as a regular HR employee (`jsmith`):

![Logged in as a domain user](screenshots/12-whoami-domain-user.png)

Once it joined, the computer shows up in Active Directory:

![The client in the domain](screenshots/13-client-in-lab-computers-ou.png)

---

## Part 2 — Locking it down with Group Policy

**Account lockout.** I set accounts to lock after 5 wrong password tries, for 15 minutes. This is the thing that stops someone from guessing passwords all day.

![Account lockout policy](screenshots/14-account-lockout-policy.png)

**Logging.** I turned on security auditing so failed logins and lockouts actually get written to the log. Without this, none of the attacks later would have shown up.

![Audit policy turned on](screenshots/15-advanced-audit-policy.png)

![Auditing logons, success and failure](screenshots/16-audit-logon-success-failure.png)

**A real restriction.** To prove Group Policy actually targets the right people, I made a rule that blocks the Sales team from opening Control Panel. Logged in as a Sales user, this is what you get:

![Control Panel blocked for Sales](screenshots/17-control-panel-blocked.png)

And `gpresult` confirms the policy landed on that user:

![gpresult showing the policy applied](screenshots/18-gpresult-sales-user.png)

---

## Part 3 — Attack 1: locking an account out

I failed a user's login on purpose until the account locked. Here's the lockout in the log (Event ID 4740):

![Account lockout event](screenshots/19-event-4740-account-lockout.png)

And the failed attempts behind it (Event ID 4771 — Kerberos pre-auth failed):

![Kerberos failures](screenshots/20-event-4771-kerberos-failures.png)

Then I did the help-desk side — unlocked the account in Active Directory, the same way you would on a real help desk:

![Unlocking the account](screenshots/21-aduc-unlock-account.png)

...which also gets logged (Event ID 4767):

![Account unlocked event](screenshots/22-event-4767-account-unlocked.png)

---

## Part 4 — Attack 2: password spray from Kali

A password spray is sneakier than brute force. Instead of hammering one account with lots of passwords (which just locks it), you try ONE common password against a whole list of users. I ran it from Kali with NetExec while capturing traffic in Wireshark (commands in `scripts/kali-commands.md`).

Here's the capture running during the attack:

![Wireshark during the attack](screenshots/23-wireshark-network-capture.png)

And the actual login attempts — you can see it trying different usernames against the server:

![Wireshark catching the spray](screenshots/24-wireshark-password-spray.png)

The spray found one valid account. But the bigger thing is what it left behind in the log: a burst of failed logins (Event ID 4625), all from one IP, all Logon Type 3 (over the network), hitting different usernames within seconds. That pattern is exactly what a SOC analyst watches for.

![The spray in the logs](screenshots/25-event-4625-spray-detected.png)

---

## What I'd do about it

If this were real, the response to that 4625 pattern would be: reset or disable the account that got hit, block the source IP, and check what that account touched after it got in.

## What I used

- **Active Directory** — domain setup, users, groups, OUs
- **Group Policy** — account lockout, password, and audit policies, plus a targeted restriction
- **Windows Event Viewer / Security logs** — Event IDs 4625, 4740, 4767, 4771
- **PowerShell** — building users and groups, checking the domain
- **Wireshark** — capturing the attack traffic
- **NetExec** — the password spray
- **VirtualBox** — the whole lab

## Files in this repo

- `scripts/create-users.ps1` — the PowerShell that builds the OUs, groups, and users
- `scripts/kali-commands.md` — the exact commands I ran from Kali for the spray
- `scripts/spray-userlist.txt` — the username list the spray used
- `screenshots/` — every step, in order
