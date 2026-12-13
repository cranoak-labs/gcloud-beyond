# Understanding an Ansible Play

Example:

```yaml
- name: Install k3s control plane
  hosts: control_plane
  become: yes
  gather_facts: false

  roles:
    - role: k3s_server
      tags:
        - k3s
        - k3s_server
```

This play targets the control-plane nodes and executes the `k3s_server` role.

---

# Line-by-Line Explanation

## Play Name

```yaml
- name: Install k3s control plane
```

A human-readable description.

When Ansible runs, you'll see:

```text
PLAY [Install k3s control plane]
```

This helps identify what the play is doing.

---

## Hosts

```yaml
hosts: control_plane
```

Specifies which inventory group should execute this play.

Example inventory:

```ini
[control_plane]
cp-01
cp-02
cp-03

[workers]
wk-01
wk-02
```

This play will only run against:

```text
cp-01
cp-02
cp-03
```

---

## Become

```yaml
become: yes
```

Tells Ansible to elevate privileges.

Equivalent to:

```bash
sudo
```

Most K3s installation tasks require root access.

Ansible will execute tasks similarly to:

```bash
sudo command
```

---

# What Is `gather_facts`?

```yaml
gather_facts: false
```

This controls whether Ansible collects system information before running tasks.

---

## Default Behavior

Normally Ansible does:

```yaml
gather_facts: true
```

and automatically collects information such as:

```text
Hostname
IP Addresses
CPU Count
Memory
Operating System
Kernel Version
Distribution
Architecture
```

Example:

```yaml
ansible_hostname
ansible_default_ipv4
ansible_distribution
ansible_kernel
ansible_memtotal_mb
```

---

## What Happens Internally?

Before your tasks run, Ansible executes:

```yaml
setup:
```

behind the scenes.

This collects hundreds of facts from the target machine.

---

## Why Disable It?

For speed.

If your role does not need facts:

```yaml
gather_facts: false
```

can significantly reduce startup time.

This is common when:

```text
Bootstraping hosts
Installing K3s
Running simple shell commands
Using inventory variables instead
```

---

## Example

Need OS information?

```yaml
gather_facts: true

- debug:
    var: ansible_distribution
```

No OS information needed?

```yaml
gather_facts: false
```

and skip the extra work.

---

# What Are Tags?

```yaml
tags:
  - k3s
  - k3s_server
```

Tags are labels attached to tasks, roles, or plays.

They allow selective execution.

---

## In This Example

The entire role receives these tags:

```yaml
k3s
k3s_server
```

---

## Running Only Tagged Tasks

Execute only K3s tasks:

```bash
ansible-playbook cluster-bootstrap.yml --tags k3s
```

Execute only server tasks:

```bash
ansible-playbook cluster-bootstrap.yml --tags k3s_server
```

---

## Why Are Tags Useful?

Imagine:

```text
Install K3s
Configure Storage
Configure Monitoring
Configure Ingress
Deploy Applications
```

Without tags:

```bash
ansible-playbook site.yml
```

runs everything.

With tags:

```bash
ansible-playbook site.yml --tags monitoring
```

runs only monitoring-related tasks.

---

# Where Are Tags Defined?

They can be defined at several levels.

---

## Play Level

```yaml
- hosts: all
  tags:
    - bootstrap
```

Everything in the play gets the tag.

---

## Role Level

```yaml
roles:
  - role: k3s_server
    tags:
      - k3s
```

Everything inside the role inherits the tag.

---

## Task Level

```yaml
- name: Install K3s
  shell: |
    curl -sfL https://get.k3s.io | sh -
  tags:
    - k3s
```

Only that task receives the tag.

---

## Viewing Available Tags

```bash
ansible-playbook cluster-bootstrap.yml --list-tags
```

Example output:

```text
TASK TAGS:
[k3s, k3s_server, monitoring, ingress]
```

---

# What Is A Role?

```yaml
roles:
  - role: k3s_server
```

A role is a reusable unit of automation.

Typical structure:

```text
roles/
└── k3s_server/
    ├── defaults/
    ├── files/
    ├── handlers/
    ├── tasks/
    ├── templates/
    ├── vars/
    └── meta/
```

The play simply says:

> Execute everything defined in the `k3s_server` role.

---

# Execution Flow

This play roughly executes as:

```text
Target Hosts
    ↓
control_plane Inventory Group
    ↓
Become Root
    ↓
Skip Fact Gathering
    ↓
Execute k3s_server Role
    ↓
Apply Tags:
    - k3s
    - k3s_server
```

---

# Summary

## `hosts`

```yaml
hosts: control_plane
```

Determines which servers receive the play.

---

## `become`

```yaml
become: yes
```

Runs tasks with elevated privileges (sudo).

---

## `gather_facts`

```yaml
gather_facts: false
```

Disables automatic collection of system information for faster execution.

---

## `roles`

```yaml
roles:
  - role: k3s_server
```

Executes a reusable package of Ansible automation.

---

## `tags`

```yaml
tags:
  - k3s
  - k3s_server
```

Labels tasks so they can be run selectively:

```bash
ansible-playbook cluster-bootstrap.yml --tags k3s
```

This is one of the reasons Ansible scales well for larger environments. Roles organize functionality, while tags allow you to run only the pieces you need without executing the entire automation stack.

# Ansible `apt` Module vs `apt update`

Example:

```yaml
- name: Update apt package cache
  apt:
    update_cache: true
    cache_valid_time: 3600
```

This Ansible task is roughly equivalent to:

```bash
apt update
```

However, the Ansible module is smarter and more idempotent.

---

# What `update_cache: true` Does

```yaml
update_cache: true
```

This tells Ansible to refresh the package metadata.

Equivalent concept:

```bash
apt update
```

Result:

```text
Download package metadata
Refresh local package cache
Make latest package versions available
```

---

# What `cache_valid_time` Does

```yaml
cache_valid_time: 3600
```

Specifies:

```text
3600 seconds = 1 hour
```

Ansible checks:

```text
Has the package cache been updated within the last hour?
```

If:

```text
Yes
```

Ansible skips the update.

If:

```text
No
```

Ansible performs:

```bash
apt update
```

---

# Why This Is Better Than Shell

Shell approach:

```yaml
- name: Update packages
  shell: apt update
```

Result:

```text
Runs every time
```

---

Ansible approach:

```yaml
- name: Update apt package cache
  apt:
    update_cache: true
    cache_valid_time: 3600
```

Result:

```text
Runs only when necessary
```

This is part of Ansible's idempotent design.

---

# Mental Translation

Ansible:

```yaml
- name: Update apt package cache
  apt:
    update_cache: true
    cache_valid_time: 3600
```

Think:

```bash
if cache_is_older_than_1_hour
then
    apt update
fi
```

---

# Key Takeaway

The Ansible module expresses the desired state:

```text
Ensure package metadata is reasonably current.
```

rather than the procedural instruction:

```text
Run apt update.
```

This is one of the reasons Ansible automation is often more maintainable than shell scripts.

---

# Summary

| Ansible                    | Rough Shell Equivalent               |
| -------------------------- | ------------------------------------ |
| `update_cache: true`     | `apt update`                       |
| `cache_valid_time: 3600` | "Only if cache is older than 1 hour" |

# Understanding `service_facts`

Example:

```yaml
- name: Gather services before configuring ufw
  service_facts:
```

This is different from:

```yaml
gather_facts: true
```

Both collect facts, but they collect different types of information.

---

# What Does `gather_facts` Collect?

Typically:

```yaml
gather_facts: true
```

Ansible automatically runs the:

```yaml
setup:
```

module.

This collects host-level information such as:

```text
Hostname
IP Addresses
CPU
Memory
Architecture
Kernel Version
Operating System
Linux Distribution
```

Examples of gathered variables:

```yaml
ansible_hostname
ansible_distribution
ansible_default_ipv4
ansible_memtotal_mb
ansible_kernel
```

Think:

```text
Tell me about the server.
```

---

# What Does `service_facts` Collect?

```yaml
- name: Gather services
  service_facts:
```

Collects information about services on the system.

Examples:

```text
sshd
nginx
docker
k3s
ufw
chronyd
```

Information gathered includes:

```text
Is the service installed?
Is it running?
Is it stopped?
Is it enabled?
```

Think:

```text
Tell me about the services.
```

---

# What Does It Create?

Running:

```yaml
service_facts:
```

creates:

```yaml
ansible_facts.services
```

Example references:

```yaml
ansible_facts.services["ssh.service"]
ansible_facts.services["ufw.service"]
ansible_facts.services["k3s.service"]
```

---

# Common Use Case

Gather service information:

```yaml
- name: Gather services
  service_facts:
```

Then make decisions:

```yaml
- name: Restart UFW
  service:
    name: ufw
    state: restarted
  when: "'ufw.service' in ansible_facts.services"
```

This prevents errors if UFW is not installed.

---

# Another Example

```yaml
- name: Gather services
  service_facts:

- name: Start K3s if installed
  service:
    name: k3s
    state: started
  when: "'k3s.service' in ansible_facts.services"
```

---

# Why Isn't `gather_facts` Enough?

Because:

```yaml
gather_facts: true
```

collects:

```text
Host Facts
```

not:

```text
Service Facts
```

You do not automatically get:

```yaml
ansible_facts.services
```

from normal fact gathering.

If you want service information, explicitly run:

```yaml
service_facts:
```

---

# Mental Model

## `gather_facts`

```text
setup module
      ↓
Host Information

Hostname
CPU
Memory
OS
Kernel
IP Addresses
```

---

## `service_facts`

```text
service_facts module
      ↓
Service Information

sshd
k3s
nginx
ufw
docker
systemd services
```

---

# Why It Often Appears Before Firewall Configuration

Example:

```yaml
- name: Gather services
  service_facts:

- name: Restart UFW
  service:
    name: ufw
    state: restarted
  when: "'ufw.service' in ansible_facts.services"
```

The playbook first discovers available services and then safely configures them.

This prevents failures such as:

```text
Service ufw not found
```

---

# Summary

| Fact Type     | Module                       | Purpose                        |
| ------------- | ---------------------------- | ------------------------------ |
| Host Facts    | `gather_facts` / `setup` | Learn about the server         |
| Service Facts | `service_facts`            | Learn about installed services |

---

## Easy Way To Remember

```text
gather_facts
    ↓
Tell me about the machine

service_facts
    ↓
Tell me about the services
```

This is a common Ansible pattern:

```text
Gather Facts
     ↓
Make Decisions
     ↓
Execute Tasks
```

which helps playbooks remain safe, intelligent, and idempotent.

---

# Understanding UFW and Swap Tasks

These tasks are common in Kubernetes and K3s installations because Kubernetes has specific requirements around firewalls and swap.

---

# Example 1: Disable UFW

```yaml
- name: Disable ufw
  systemd:
    name: ufw
    enabled: false
    state: stopped
  when: "'ufw.service' in ansible_facts['services']"
```

---

# What Is UFW?

UFW stands for:

```text
Uncomplicated Firewall
```

It is Ubuntu's simplified frontend for:

```text
iptables
nftables
```

Check status manually:

```bash
sudo ufw status
```

---

# What Does This Task Do?

## Disable Autostart

```yaml
enabled: false
```

Equivalent concept:

```bash
sudo systemctl disable ufw
```

UFW will not start automatically after reboot.

---

## Stop The Service

```yaml
state: stopped
```

Equivalent concept:

```bash
sudo systemctl stop ufw
```

Stops the firewall immediately.

---

# What Is The `when` Statement?

```yaml
when: "'ufw.service' in ansible_facts['services']"
```

This is a conditional.

The task only runs if:

```text
ufw.service exists
```

on the target machine.

---

# Why Is This Safe?

Earlier in the playbook:

```yaml
- name: Gather services
  service_facts:
```

created:

```yaml
ansible_facts.services
```

which contains information about installed services.

Ansible evaluates:

```yaml
'ufw.service' in ansible_facts['services']
```

If:

```text
True
```

then:

```yaml
systemd:
```

runs.

If:

```text
False
```

the task is skipped.

---

# Mental Translation

```text
If UFW exists
    Stop it
    Disable it
Else
    Skip
```

---

# Why Do K3s/Kubernetes Projects Often Do This?

Kubernetes manages networking itself.

Components include:

```text
Flannel
Calico
Cilium
Kube-Proxy
```

Traditional host firewalls can interfere with cluster communication.

Many lab and learning environments therefore disable UFW initially.

---

# Example 2: Disable Swap

```yaml
- name: Disable swap immediately
  command: swapoff -a
  when: (ansible_facts['swaptotal_mb'] | default(0) | int) > 0
```

---

# What Is Swap?

Swap is disk space used as emergency memory when RAM is exhausted.

Traditional Linux:

```text
RAM Full
    ↓
Move Pages To Disk
    ↓
Swap Space
```

View swap:

```bash
free -h
```

Example:

```text
Swap: 4.0G
```

---

# What Does `swapoff -a` Do?

Command:

```bash
swapoff -a
```

Disables all active swap devices immediately.

Before:

```text
Swap Enabled
```

After:

```text
Swap Disabled
```

---

# Why Does Kubernetes Care?

Historically Kubernetes expects:

```text
Swap Disabled
```

because swap can make resource management less predictable.

Many Kubernetes distributions, installation guides, and certification environments disable swap during cluster setup.

---

# Understanding The Condition

```yaml
when: (ansible_facts['swaptotal_mb'] | default(0) | int) > 0
```

Ansible checks:

```yaml
ansible_facts['swaptotal_mb']
```

which contains:

```text
Total swap size in MB
```

Example:

```yaml
swaptotal_mb: 4096
```

---

# What Does The Filter Chain Mean?

```yaml
default(0)
```

If the value does not exist:

```text
Use 0
```

---

```yaml
int
```

Convert the value into an integer.

---

# Final Logic

Equivalent pseudocode:

```python
swap_total = ansible_facts.get("swaptotal_mb", 0)

if int(swap_total) > 0:
    run("swapoff -a")
```

---

# Why Use The Condition?

Without it:

```yaml
command: swapoff -a
```

would execute every run.

With the condition:

```yaml
when: (ansible_facts['swaptotal_mb'] | default(0) | int) > 0
```

Ansible only runs the command when swap actually exists.

This is another example of Ansible's idempotent philosophy.

---

# Summary

## Disable UFW

```yaml
systemd:
  name: ufw
  enabled: false
  state: stopped
```

Equivalent concepts:

```bash
systemctl stop ufw
systemctl disable ufw
```

Purpose:

```text
Disable Ubuntu firewall if installed.
```

---

## Disable Swap

```yaml
command: swapoff -a
```

Equivalent command:

```bash
swapoff -a
```

Purpose:

```text
Disable swap for Kubernetes compatibility.
```

---

## Conditions

UFW:

```yaml
when: "'ufw.service' in ansible_facts['services']"
```

Meaning:

```text
Only run if UFW exists.
```

Swap:

```yaml
when: (ansible_facts['swaptotal_mb'] | default(0) | int) > 0
```

Meaning:

```text
Only run if swap is enabled.
```

These are good examples of Ansible's typical workflow:

```text
Gather Facts
      ↓
Evaluate Conditions
      ↓
Perform Action
```

which makes automation safer, smarter, and more repeatable.

---

# Understanding the Swap Regex

Task:

```yaml
- name: Disable swap entries in fstab
  replace:
    path: /etc/fstab
    regexp: '^(\S+\s+\S+\s+swap\s+.*)$'
    replace: '# \1'
```

This task searches `/etc/fstab` for swap entries and comments them out.

---

# Example

Before:

```fstab
/dev/sda2 none swap sw 0 0
```

After:

```fstab
# /dev/sda2 none swap sw 0 0
```

This prevents swap from being re-enabled after a reboot.

---

# Understanding the Regex

Regex:

```regex
^(\S+\s+\S+\s+swap\s+.*)$
```

Let's break it down.

---

## Part 1: `^`

```regex
^
```

Means:

```text
Start of line
```

Example:

```text
/dev/sda2 none swap sw 0 0
^
```

Match begins here.

---

## Part 2: `(` and `)`

```regex
(...)
```

Creates a capture group.

Everything matched inside the parentheses is remembered.

This becomes:

```text
\1
```

later in the replacement string.

Think:

```text
Capture the whole swap line
```

---

## Part 3: `\S+`

```regex
\S+
```

Meaning:

```text
One or more non-whitespace characters
```

Examples:

```text
/dev/sda2
UUID=1234
/dev/mapper/vg0-swap
```

---

## Part 4: `\s+`

```regex
\s+
```

Meaning:

```text
One or more spaces/tabs
```

Matches the spacing between fields.

Example:

```text
/dev/sda2 none swap sw 0 0
          ↑
```

---

## Part 5: Second `\S+`

```regex
\S+
```

Matches the second field.

Example:

```text
none
```

from:

```text
/dev/sda2 none swap sw 0 0
```

---

## Part 6: Literal `swap`

```regex
swap
```

Must match:

```text
swap
```

exactly.

This is what identifies swap entries.

Example:

```text
/dev/sda2 none swap sw 0 0
                 ^^^^
```

---

## Part 7: `.*`

```regex
.*
```

Means:

```text
Everything else until end of line
```

Examples:

```text
sw 0 0
defaults 0 0
pri=5 0 0
```

---

## Part 8: `$`

```regex
$
```

Means:

```text
End of line
```

So the regex must match the entire line.

---

# Visual Breakdown

Line:

```text
/dev/sda2 none swap sw 0 0
```

Mapping:

```text
^
(
/dev/sda2   -> \S+
            -> \s+
none        -> \S+
            -> \s+
swap        -> swap
            -> \s+
sw 0 0      -> .*
)
$
```

Entire line becomes capture group:

```text
\1
```

---

# Understanding the Replacement

Replacement:

```yaml
replace: '# \1'
```

Meaning:

```text
Take the captured line
and place a # in front of it.
```

---

## Before

```text
/dev/sda2 none swap sw 0 0
```

Captured as:

```text
\1
```

---

## After

```text
# /dev/sda2 none swap sw 0 0
```

---

# Equivalent Logic

Pseudo-code:

```python
for line in fstab:

    if "swap" entry:
        line = "# " + line
```

---

# Why Not Use `sed`?

You could do:

```bash
sed -i 's/^.*swap.*$/# &/' /etc/fstab
```

But Ansible's `replace` module provides:

- Better readability
- Idempotent behavior
- Easier maintenance
- Consistent automation

---

# Why Kubernetes/K3s Uses This

Kubernetes typically expects:

```text
Swap Disabled
```

Two steps are required:

### Disable Immediately

```yaml
command: swapoff -a
```

Current session:

```text
Swap OFF
```

---

### Disable Permanently

```yaml
replace:
  path: /etc/fstab
```

Future reboots:

```text
Swap stays OFF
```

---

# Easy Way To Read the Regex

```regex
^(\S+\s+\S+\s+swap\s+.*)$
```

In plain English:

> Match an entire `/etc/fstab` line whose filesystem type is `swap`, capture the whole line, and let me comment it out.

That's all this Ansible task is doing.

---

# Understanding the Swap Regex

Task:

```yaml
- name: Disable swap entries in fstab
  replace:
    path: /etc/fstab
    regexp: '^(\S+\s+\S+\s+swap\s+.*)$'
    replace: '# \1'
```

This task searches `/etc/fstab` for swap entries and comments them out.

---

# Example

Before:

```fstab
/dev/sda2 none swap sw 0 0
```

After:

```fstab
# /dev/sda2 none swap sw 0 0
```

This prevents swap from being re-enabled after a reboot.

---

# Understanding the Regex

Regex:

```regex
^(\S+\s+\S+\s+swap\s+.*)$
```

Let's break it down.

---

## Part 1: `^`

```regex
^
```

Means:

```text
Start of line
```

Example:

```text
/dev/sda2 none swap sw 0 0
^
```

Match begins here.

---

## Part 2: `(` and `)`

```regex
(...)
```

Creates a capture group.

Everything matched inside the parentheses is remembered.

This becomes:

```text
\1
```

later in the replacement string.

Think:

```text
Capture the whole swap line
```

---

## Part 3: `\S+`

```regex
\S+
```

Meaning:

```text
One or more non-whitespace characters
```

Examples:

```text
/dev/sda2
UUID=1234
/dev/mapper/vg0-swap
```

---

## Part 4: `\s+`

```regex
\s+
```

Meaning:

```text
One or more spaces/tabs
```

Matches the spacing between fields.

Example:

```text
/dev/sda2 none swap sw 0 0
          ↑
```

---

## Part 5: Second `\S+`

```regex
\S+
```

Matches the second field.

Example:

```text
none
```

from:

```text
/dev/sda2 none swap sw 0 0
```

---

## Part 6: Literal `swap`

```regex
swap
```

Must match:

```text
swap
```

exactly.

This is what identifies swap entries.

Example:

```text
/dev/sda2 none swap sw 0 0
                 ^^^^
```

---

## Part 7: `.*`

```regex
.*
```

Means:

```text
Everything else until end of line
```

Examples:

```text
sw 0 0
defaults 0 0
pri=5 0 0
```

---

## Part 8: `$`

```regex
$
```

Means:

```text
End of line
```

So the regex must match the entire line.

---

# Visual Breakdown

Line:

```text
/dev/sda2 none swap sw 0 0
```

Mapping:

```text
^
(
/dev/sda2   -> \S+
            -> \s+
none        -> \S+
            -> \s+
swap        -> swap
            -> \s+
sw 0 0      -> .*
)
$
```

Entire line becomes capture group:

```text
\1
```

---

# Understanding the Replacement

Replacement:

```yaml
replace: '# \1'
```

Meaning:

```text
Take the captured line
and place a # in front of it.
```

---

## Before

```text
/dev/sda2 none swap sw 0 0
```

Captured as:

```text
\1
```

---

## After

```text
# /dev/sda2 none swap sw 0 0
```

---

# Equivalent Logic

Pseudo-code:

```python
for line in fstab:

    if "swap" entry:
        line = "# " + line
```

---

# Why Not Use `sed`?

You could do:

```bash
sed -i 's/^.*swap.*$/# &/' /etc/fstab
```

But Ansible's `replace` module provides:

- Better readability
- Idempotent behavior
- Easier maintenance
- Consistent automation

---

# Why Kubernetes/K3s Uses This

Kubernetes typically expects:

```text
Swap Disabled
```

Two steps are required:

### Disable Immediately

```yaml
command: swapoff -a
```

Current session:

```text
Swap OFF
```

---

### Disable Permanently

```yaml
replace:
  path: /etc/fstab
```

Future reboots:

```text
Swap stays OFF
```

---

# Easy Way To Read the Regex

```regex
^(\S+\s+\S+\s+swap\s+.*)$
```

In plain English:

> Match an entire `/etc/fstab` line whose filesystem type is `swap`, capture the whole line, and let me comment it out.

That's all this Ansible task is doing.

---

# Understanding the K3s Host Firewall Script

This task creates a shell script on the target machine.

```yaml
- name: Install host firewall helper for k3s networking
  copy:
    dest: /usr/local/sbin/k3s-host-firewall.sh
    mode: "0755"
    content: |
      ...
```

Ansible writes the script directly to:

```text
/usr/local/sbin/k3s-host-firewall.sh
```

and makes it executable:

```text
0755
```

Equivalent to:

```bash
chmod 755 /usr/local/sbin/k3s-host-firewall.sh
```

---

# The Part Most People Find Difficult

The complex section is:

```bash
for cidr in {{ (hostvars[inventory_hostname].node_private_cidr | default('')) | quote }} {{ k3s_cluster_cidr | quote }} {{ k3s_service_cidr | quote }}; do

  [[ -n "$cidr" ]] || continue

  iptables ...
done
```

Let's break it down.

---

# What Is A CIDR?

Examples:

```text
10.0.0.0/24
10.42.0.0/16
10.43.0.0/16
```

These represent entire networks rather than single IP addresses.

For K3s:

```text
Node Network
10.0.0.0/24

Pod Network
10.42.0.0/16

Service Network
10.43.0.0/16
```

---

# What Values Are Being Inserted?

Ansible replaces:

```jinja2
{{ hostvars[inventory_hostname].node_private_cidr }}
```

with something like:

```text
10.0.0.0/24
```

---

And:

```jinja2
{{ k3s_cluster_cidr }}
```

with:

```text
10.42.0.0/16
```

---

And:

```jinja2
{{ k3s_service_cidr }}
```

with:

```text
10.43.0.0/16
```

---

# What The Script Looks Like After Rendering

After Ansible processes the template, the shell sees:

```bash
for cidr in \
  "10.0.0.0/24" \
  "10.42.0.0/16" \
  "10.43.0.0/16"
do
  ...
done
```

---

# Understanding The Loop

Shell loop:

```bash
for cidr in value1 value2 value3
do
    ...
done
```

means:

```text
Iteration 1:
    cidr = value1

Iteration 2:
    cidr = value2

Iteration 3:
    cidr = value3
```

---

# Example Walkthrough

Iteration 1:

```bash
cidr="10.0.0.0/24"
```

---

Iteration 2:

```bash
cidr="10.42.0.0/16"
```

---

Iteration 3:

```bash
cidr="10.43.0.0/16"
```

---

# Why The Empty Check?

This line:

```bash
[[ -n "$cidr" ]] || continue
```

means:

```text
If cidr is NOT empty
    continue processing

Otherwise
    skip this iteration
```

Equivalent pseudo-code:

```python
for cidr in cidrs:

    if cidr == "":
        continue
```

This protects against missing variables.

---

# Understanding The iptables Commands

Example:

```bash
iptables -C INPUT -s "$cidr" -j ACCEPT
```

Checks:

```text
Does this rule already exist?
```

---

If it does not exist:

```bash
iptables -I INPUT 1 -s "$cidr" -j ACCEPT
```

adds it.

Think:

```text
Check
    ↓
Add If Missing
```

This is an idempotent firewall pattern.

---

# INPUT Chain

```bash
iptables -I INPUT 1 -s "$cidr" -j ACCEPT
```

Allows:

```text
Traffic FROM this network
TO this node
```

Example:

```text
10.42.0.0/16
      ↓
K3s Node
```

---

# OUTPUT Chain

```bash
iptables -I OUTPUT 1 -d "$cidr" -j ACCEPT
```

Allows:

```text
Traffic FROM this node
TO this network
```

---

# FORWARD Chain

```bash
iptables -I FORWARD 1 -s "$cidr" -j ACCEPT

iptables -I FORWARD 1 -d "$cidr" -j ACCEPT
```

Allows:

```text
Traffic passing through the node
```

This is especially important for Kubernetes networking.

---

# Why Kubernetes Needs This

K3s networking involves several networks:

```text
Node Network
      ↓
Pod Network
      ↓
Service Network
```

Pods need to communicate:

```text
Pod A
   ↓
Pod B

Pod
   ↓
Service

Node
   ↓
Pod
```

If IPTables blocks those networks, cluster communication breaks.

---

# Visualizing The Loop

Given:

```text
Node CIDR      = 10.0.0.0/24
Cluster CIDR   = 10.42.0.0/16
Service CIDR   = 10.43.0.0/16
```

The loop performs:

```text
CIDR #1
  └─ Create Allow Rules

CIDR #2
  └─ Create Allow Rules

CIDR #3
  └─ Create Allow Rules
```

Result:

```text
INPUT   allow 10.0.0.0/24
INPUT   allow 10.42.0.0/16
INPUT   allow 10.43.0.0/16

OUTPUT  allow 10.0.0.0/24
OUTPUT  allow 10.42.0.0/16
OUTPUT  allow 10.43.0.0/16

FORWARD allow 10.0.0.0/24
FORWARD allow 10.42.0.0/16
FORWARD allow 10.43.0.0/16
```

---

# Equivalent Python

For someone learning Go and Python, this shell loop is conceptually:

```python
cidrs = [
    node_private_cidr,
    k3s_cluster_cidr,
    k3s_service_cidr
]

for cidr in cidrs:

    if not cidr:
        continue

    ensure_firewall_rule_exists(cidr)
```

---

# Easy Way To Remember

The entire loop is simply:

> For every Kubernetes-related network (Node, Pod, Service), make sure IPTables allows traffic to flow through the node.

That is why you'll commonly see these CIDRs referenced in K3s, RKE2, and Kubernetes node-preparation playbooks.

---

# UFW vs IPTables in Kubernetes

One of the most common sources of confusion in Kubernetes environments is understanding the relationship between:

```text
UFW
iptables
Linux Kernel Firewall
```

These are not the same thing.

---

# The Firewall Stack

Think of the Linux firewall stack like this:

```text
UFW
  ↓
iptables
  ↓
Linux Kernel Firewall
```

UFW is simply a management tool that creates and manages iptables rules.

The actual firewall enforcement occurs in the Linux kernel.

---

# What Happens When UFW Is Disabled?

Example:

```yaml
- name: Disable ufw
  systemd:
    name: ufw
    enabled: false
    state: stopped
```

Equivalent commands:

```bash
systemctl stop ufw
systemctl disable ufw
```

This means:

```text
UFW is no longer managing firewall rules.
```

It does **not** mean:

```text
The Linux firewall no longer exists.
```

---

# What Happens Next?

The playbook installs a custom script:

```text
/usr/local/sbin/k3s-host-firewall.sh
```

The script manages firewall rules directly with:

```bash
iptables
```

Examples:

```bash
iptables -I INPUT ...
iptables -I OUTPUT ...
iptables -I FORWARD ...
```

The architecture becomes:

```text
Before

UFW
  ↓
iptables
  ↓
Kernel Firewall
```

After:

```text
Custom Script
  ↓
iptables
  ↓
Kernel Firewall
```

The firewall still exists.

The management layer simply changes.

---

# Why Would a Kubernetes Administrator Do This?

Kubernetes networking relies heavily on:

```text
Flannel
Calico
Cilium
Kube-Proxy
```

These components interact directly with iptables.

As a result, many Kubernetes environments choose:

```text
Disable UFW
        ↓
Manage iptables directly
```

rather than:

```text
Keep UFW
        ↓
Manage firewall through UFW
```

This provides more predictable control over cluster networking.

---

# Is the System Still Protected?

That depends entirely on the iptables rules.

---

## Scenario 1

```text
UFW Disabled
iptables Empty
```

Result:

```text
Potentially insecure
```

No meaningful firewall protection exists.

---

## Scenario 2

```text
UFW Disabled
iptables Managed
```

Result:

```text
Potentially secure
```

Firewall protection exists through custom iptables rules.

This appears to be the approach used in the K3s playbook.

---

# What This Script Is Doing

The script creates firewall allow rules for important Kubernetes networks:

```text
Node Network
Cluster (Pod) Network
Service Network
```

Examples:

```text
10.0.0.0/24
10.42.0.0/16
10.43.0.0/16
```

These CIDRs represent:

```text
Node-to-Node Communication
Pod-to-Pod Communication
Pod-to-Service Communication
```

The script ensures traffic can move correctly through the cluster.

---

# Why This Matters

Kubernetes networking requires communication between:

```text
Nodes
Pods
Services
```

If firewall rules block these networks:

```text
Pods Cannot Communicate
Services Fail
Cluster Networking Breaks
```

The script ensures required communication paths remain open.

---

# Is This CIS-Compliant?

Not necessarily.

CIS generally encourages:

```text
Firewall Enabled
Restrictive Rules
Least Privilege
```

Disabling UFW is often a learning-lab or operational simplification rather than a CIS recommendation.

However:

```text
Disable UFW
        ↓
Replace with properly managed iptables
```

can still be secure if implemented carefully.

The critical question is:

```text
What firewall rules replace UFW?
```

not simply:

```text
Was UFW disabled?
```

---

# Educational Takeaway

A common misconception is:

```text
Disable UFW
      =
No Firewall
```

In reality:

```text
Disable UFW
      ↓
Stop Using UFW
```

The Linux kernel firewall remains available.

This K3s playbook replaces:

```text
UFW Management
```

with:

```text
Direct iptables Management
```

which is a common Kubernetes administration pattern because many Kubernetes networking components already work directly with iptables.

---

# Easy Way To Remember

```text
UFW
    =
Firewall Management Tool

iptables
    =
Firewall Rules Engine

Linux Kernel
    =
Actual Firewall
```

Disabling UFW does not disable the Linux firewall.

It simply means another tool is responsible for managing firewall rules.

---

# Understanding `set_fact` and Determining the Node IP

Task:

```yaml
- name: Determine control-plane node IP
  set_fact:
    k3s_node_ip: "{{ node_private_ip | default(ansible_facts['default_ipv4']['address']) }}"
```

This task calculates the IP address that K3s should use for the node and stores it in a new Ansible variable.

---

# What Is `set_fact`?

`set_fact` creates a variable during playbook execution.

Example:

```yaml
- set_fact:
    my_variable: "hello"
```

After this task runs:

```yaml
my_variable
```

contains:

```text
hello
```

Think:

```text
Compute Value
      ↓
Store In Variable
      ↓
Use Later
```

---

# What Variable Is Being Created?

```yaml
k3s_node_ip
```

After the task runs, other tasks can reference:

```yaml
{{ k3s_node_ip }}
```

---

# Understanding The Expression

```yaml
{{ node_private_ip | default(ansible_facts['default_ipv4']['address']) }}
```

This means:

> Use `node_private_ip` if it exists, otherwise use the machine's primary IPv4 address.

---

# The Variables

## Option 1: `node_private_ip`

Typically defined in inventory:

```yaml
cp-01:
  node_private_ip: 10.0.1.10
```

or

```ini
cp-01 node_private_ip=10.0.1.10
```

This is usually the preferred value.

---

## Option 2: Default IPv4 Address

If `node_private_ip` does not exist:

```yaml
ansible_facts['default_ipv4']['address']
```

is used.

Example:

```yaml
10.0.1.10
```

This comes from Ansible facts.

Equivalent shell concept:

```bash
ip route
```

or

```bash
ip addr
```

Ansible identifies the system's primary network interface and extracts its IP address.

---

# Understanding `default()`

```yaml
a | default(b)
```

means:

```text
Use a if it exists.
Otherwise use b.
```

---

# Example 1 - Inventory Defines Node IP

Inventory:

```yaml
node_private_ip: 10.0.1.10
```

Evaluation:

```yaml
node_private_ip | default(...)
```

Result:

```text
10.0.1.10
```

Final variable:

```yaml
k3s_node_ip = 10.0.1.10
```

---

# Example 2 - Inventory Does Not Define Node IP

No variable:

```yaml
node_private_ip
```

exists.

Ansible falls back to:

```yaml
ansible_facts['default_ipv4']['address']
```

Example:

```text
10.0.1.25
```

Final variable:

```yaml
k3s_node_ip = 10.0.1.25
```

---

# Equivalent Python

```python
if node_private_ip exists:
    k3s_node_ip = node_private_ip
else:
    k3s_node_ip = default_ipv4_address
```

---

# Equivalent Bash Concept

```bash
K3S_NODE_IP="${NODE_PRIVATE_IP:-$DEFAULT_IP}"
```

Very similar to:

```bash
${VAR:-default}
```

which you've already encountered.

---

# Why Is This Needed?

K3s needs to know:

```text
Which IP address should this node advertise?
```

Examples:

```text
Public IP
Private IP
Loopback IP
```

For a private OCI cluster, you typically want:

```text
Private IP
```

such as:

```text
10.0.1.10
```

rather than:

```text
129.x.x.x
```

or:

```text
127.0.0.1
```

---

# Typical OCI Example

Control Plane Nodes:

```text
cp-01 = 10.0.1.10
cp-02 = 10.0.1.11
cp-03 = 10.0.1.12
```

Inventory:

```yaml
cp-01:
  node_private_ip: 10.0.1.10

cp-02:
  node_private_ip: 10.0.1.11

cp-03:
  node_private_ip: 10.0.1.12
```

Result:

```yaml
k3s_node_ip
```

always resolves to the desired private address.

---

# Easy Way To Read This Task

```yaml
set_fact:
  k3s_node_ip: "{{ node_private_ip | default(ansible_facts['default_ipv4']['address']) }}"
```

In plain English:

> Create a variable called `k3s_node_ip`. If the inventory already specifies a private node IP, use it. Otherwise, use the server's primary IPv4 address discovered by Ansible.
>
> ---
>
>
>
> # Understanding Helm Architecture Detection
>
> Task:
>
> ```yaml
> - name: Resolve Helm architecture
>   set_fact:
>     helm_arch: "{{ {'x86_64': 'amd64', 'aarch64': 'arm64'}.get(ansible_facts['architecture'], ansible_facts['architecture']) }}"
> ```
> This task determines which CPU architecture string should be used when downloading Helm.
>
> ---
>
> # Why Is This Needed?
>
> Linux reports architectures differently than many software vendors.
>
> For example:
>
> Linux may report:
>
> ```text
> x86_64
> ```
> but Helm releases are published as:
>
> ```text
> amd64
> ```
> Similarly:
>
> Linux:
>
> ```text
> aarch64
> ```
> Helm:
>
> ```text
> arm64
> ```
> This task performs the translation.
>
> ---
>
> # What Is Being Created?
>
> ```yaml
> helm_arch
> ```
> After this task runs:
>
> ```yaml
> {{ helm_arch }}
> ```
> contains the architecture name that Helm expects.
>
> ---
>
> # Breaking It Down
>
> The expression:
>
> ```yaml
> {{ {'x86_64': 'amd64', 'aarch64': 'arm64'}.get(ansible_facts['architecture'], ansible_facts['architecture']) }}
> ```
> contains three concepts:
>
> 1. A dictionary
> 2. A lookup
> 3. A fallback value
>
> ---
>
> # Part 1: The Dictionary
>
> ```python
> {
>   'x86_64': 'amd64',
>   'aarch64': 'arm64'
> }
> ```
> Think of this as:
>
> ```text
> Translation Table
>
> Linux Value    Helm Value
> -----------    ----------
> x86_64    ->   amd64
> aarch64   ->   arm64
> ```
> ---
>
> # Part 2: The Architecture Fact
>
> Ansible collects:
>
> ```yaml
> ansible_facts['architecture']
> ```
> Possible values:
>
> ```text
> x86_64
> aarch64
> armv7l
> amd64
> ```
> Example:
>
> ```yaml
> ansible_facts['architecture']
> ```
> returns:
>
> ```text
> x86_64
> ```
> ---
>
> # Part 3: The `.get()` Method
>
> This is Python syntax.
>
> ```python
> dictionary.get(key, default)
> ```
> Meaning:
>
> ```text
> Look up key
> If found:
>     return value
> Else:
>     return default
> ```
> ---
>
> # Example 1: x86_64
>
> System:
>
> ```text
> x86_64
> ```
> Lookup:
>
> ```python
> {
>   'x86_64': 'amd64',
>   'aarch64': 'arm64'
> }.get('x86_64', 'x86_64')
> ```
> Result:
>
> ```text
> amd64
> ```
> ---
>
> # Example 2: aarch64
>
> System:
>
> ```text
> aarch64
> ```
> Lookup:
>
> ```python
> {
>   'x86_64': 'amd64',
>   'aarch64': 'arm64'
> }.get('aarch64', 'aarch64')
> ```
> Result:
>
> ```text
> arm64
> ```
> ---
>
> # Example 3: Unknown Architecture
>
> System:
>
> ```text
> armv7l
> ```
> Lookup:
>
> ```python
> {
>   'x86_64': 'amd64',
>   'aarch64': 'arm64'
> }.get('armv7l', 'armv7l')
> ```
> Result:
>
> ```text
> armv7l
> ```
> The fallback value is returned unchanged.
>
> ---
>
> # Why Use `.get()`?
>
> Without `.get()`:
>
> ```python
> dictionary[key]
> ```
> fails if the key does not exist.
>
> Example:
>
> ```python
> {'x86_64':'amd64'}['armv7l']
> ```
> Error:
>
> ```text
> KeyError
> ```
> ---
>
> Using `.get()`:
>
> ```python
> dictionary.get('armv7l', 'armv7l')
> ```
> returns:
>
> ```text
> armv7l
> ```
> No error occurs.
>
> ---
>
> # Equivalent Python
>
> ```python
> architecture = ansible_facts['architecture']
>
> translations = {
>     "x86_64": "amd64",
>     "aarch64": "arm64"
> }
>
> helm_arch = translations.get(
>     architecture,
>     architecture
> )
> ```
> ---
>
> # Equivalent Logic
>
> Pseudo-code:
>
> ```text
> IF architecture == x86_64
>     helm_arch = amd64
>
> ELSE IF architecture == aarch64
>     helm_arch = arm64
>
> ELSE
>     helm_arch = architecture
> ```
> ---
>
> # Why Helm Needs This
>
> Helm release downloads are published using names like:
>
> ```text
> helm-v3.17-linux-amd64.tar.gz
>
> helm-v3.17-linux-arm64.tar.gz
> ```
> not:
>
> ```text
> helm-v3.17-linux-x86_64.tar.gz
> ```
> Therefore the role converts:
>
> ```text
> x86_64
> ```
> to:
>
> ```text
> amd64
> ```
> before constructing the download URL.
>
> ---
>
> # Practical Example
>
> Machine:
>
> ```text
> Oracle Linux 9
> Architecture: x86_64
> ```
> Ansible fact:
>
> ```yaml
> ansible_facts['architecture']
> ```
> returns:
>
> ```text
> x86_64
> ```
> Task computes:
>
> ```yaml
> helm_arch = amd64
> ```
> Resulting download:
>
> ```text
> helm-v3.xx-linux-amd64.tar.gz
> ```
> ---
>
> # Easy Way To Remember
>
> This task is simply:
>
>> Translate Linux CPU architecture names into the architecture names expected by Helm downloads.
>>
>
> Example:
>
> ```text
> x86_64  → amd64
> aarch64 → arm64
> ```
> while safely handling unknown architectures using a fallback value.

---

# Understanding the Cloudflare SSH/API Tunnel Role (`cloudflared_tunnel`)

This role installs `cloudflared` on the control-plane node and registers it
as a systemd service so the k3s API server becomes reachable through a
Cloudflare Tunnel instead of (or alongside) direct public-IP SSH or the OCI
Bastion. The task file introduces a few patterns not covered above:
re-detecting architecture per-package (not just per-host), the
check-before-install idiom, and an idempotency marker file for a secret
that Ansible has no native module to manage.

---

## Re-checking Architecture at the Package Level

```yaml
- name: Map node architecture to the cloudflared package architecture
  set_fact:
    cloudflared_deb_arch: "{{ 'arm64' if ansible_facts['architecture'] == 'aarch64' else 'amd64' }}"

- name: Check installed cloudflared package architecture
  command: dpkg-query -W -f='${Architecture}' cloudflared
  register: cloudflared_pkg_arch
  changed_when: false
  failed_when: false

- name: Remove a cloudflared package installed for the wrong architecture
  apt:
    name: cloudflared
    state: absent
  when:
    - cloudflared_pkg_arch.rc == 0
    - cloudflared_pkg_arch.stdout.strip() != cloudflared_deb_arch
```

This is the same `x86_64`/`aarch64` → `amd64`/`arm64` translation used for
Helm downloads earlier in this guide, but applied a second time here for a
different reason: OCI's A1.Flex shape is ARM64, but a node could have been
re-imaged, or the `.deb` cached from a previous run could be stale. Rather
than trusting that the installed package matches the current host,
`dpkg-query` asks the package manager directly what architecture is
actually installed, and the role removes it if it disagrees with what this
host needs — self-healing instead of assuming.

`failed_when: false` on the `dpkg-query` check means "it's fine if
`cloudflared` isn't installed yet" — `rc != 0` in that case simply skips
the removal task below it, rather than failing the whole play.

---

## Check-Before-Install

```yaml
- name: Check for a working cloudflared binary
  command: cloudflared --version
  register: cloudflared_installed
  changed_when: false
  failed_when: false

- name: Download cloudflared package for this node's architecture
  get_url:
    url: "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-{{ cloudflared_deb_arch }}.deb"
    dest: "/tmp/cloudflared-{{ cloudflared_deb_arch }}.deb"
    mode: "0644"
  when: cloudflared_installed.rc != 0

- name: Install cloudflared package
  apt:
    deb: "/tmp/cloudflared-{{ cloudflared_deb_arch }}.deb"
  when: cloudflared_installed.rc != 0
```

A `command` task with `failed_when: false` is a common Ansible idiom for
"probe, don't assert." `cloudflared --version` either succeeds (binary
present, `rc == 0`) or fails (`rc != 0`, binary missing or broken) — either
way the task itself is never considered a failure, so the play keeps going
and the *next* two tasks decide what to do based on `cloudflared_installed.rc`.

This avoids re-downloading a ~30 MB release asset from GitHub on every
single Ansible run just to re-install something that's already correctly
in place — the download and install only happen when the probe says the
binary is actually missing.

---

## Idempotency for a Secret With No Native Module

Unlike a package (`apt`) or a service (`systemd`), there is no Ansible
module for "is this specific Cloudflare Tunnel token already installed?" —
`cloudflared service install <token>` is an opaque one-shot CLI command.
The role solves this with a plain marker file and manual comparison:

```yaml
- name: Check for an existing cloudflared tunnel token marker
  stat:
    path: /etc/cloudflared/.ansible_tunnel_token
  register: cloudflared_token_marker

- name: Read existing tunnel token marker
  slurp:
    src: /etc/cloudflared/.ansible_tunnel_token
  register: cloudflared_token_marker_content
  when: cloudflared_token_marker.stat.exists

- name: Determine whether the tunnel service needs (re)installing
  set_fact:
    cloudflared_token_changed: "{{ not cloudflared_token_marker.stat.exists or (cloudflared_token_marker_content.content | b64decode) != cloudflare_tunnel_token }}"
```

`stat` answers "does this file exist?" without reading it.
`slurp` reads a remote file's contents back to the control node — but
always **base64-encoded**, regardless of the file's actual content, which
is why `b64decode` is required before comparing it to
`cloudflare_tunnel_token` as plain text.

The `cloudflared_token_changed` fact is then the single source of truth
used by every task below it:

```yaml
- name: Remove a previously installed cloudflared service before reconfiguring
  command: cloudflared service uninstall
  when:
    - cloudflared_token_changed
    - cloudflared_token_marker.stat.exists
  failed_when: false

- name: Install cloudflared as a systemd service using the tunnel token
  command: "cloudflared service install {{ cloudflare_tunnel_token }}"
  when: cloudflared_token_changed
  notify: Restart cloudflared

- name: Record the installed tunnel token marker
  copy:
    dest: /etc/cloudflared/.ansible_tunnel_token
    content: "{{ cloudflare_tunnel_token }}"
    mode: "0600"
  when: cloudflared_token_changed
```

If the token is unchanged, none of these three tasks run — a repeated
`ansible-playbook` run against an already-configured node is a true no-op.
If the token *has* changed (for example, the tunnel was recreated in
Terraform, producing a new token), the old service registration is torn
down first, the new one is installed, and the marker file is rewritten to
match — so the next run correctly sees "unchanged" again.

---

## `notify` and Handlers

```yaml
- name: Install cloudflared as a systemd service using the tunnel token
  command: "cloudflared service install {{ cloudflare_tunnel_token }}"
  when: cloudflared_token_changed
  notify: Restart cloudflared
```

```yaml
# handlers/main.yml
- name: Restart cloudflared
  systemd:
    name: cloudflared
    daemon_reload: true
    enabled: true
    state: restarted
```

`notify` doesn't run the handler immediately — it queues it. Handlers only
run once, at the end of the play, and only if a task that notified them
actually reported `changed`. This matters here because
`cloudflared service install` both writes a new systemd unit file *and*
needs `daemon_reload` before `systemd` will pick it up — bundling that into
a handler means the reload only happens on the run that actually changed
something, not on every run that merely checks and finds nothing to do.

---

## Easy Way To Remember

> Probe first (`command` + `failed_when: false`), decide with a fact
> (`set_fact`), then make every subsequent task's `when:` condition read
> off that one fact — that's how Ansible expresses "idempotent" for things
> it has no built-in module for.

---

# Understanding the Cloudflare Headlamp Tunnel Role (`headlamp_cloudflare_tunnel`)

This role publishes the in-cluster Headlamp web UI through a second,
independent Cloudflare Tunnel. Unlike `cloudflared_tunnel` above (a host
systemd service proxying to `127.0.0.1:6443`), this tunnel's `cloudflared`
runs *inside the cluster* as a Deployment, because its target —
`http://headlamp.kube-system.svc.cluster.local:80` — is only reachable
from the pod network. The role applies a rendered Kubernetes manifest with
`kubectl` from the control-plane node itself, the same
template-then-apply pattern used by `argocd_prometheus_app`.

---

## Guarding Preconditions with `fail`

```yaml
- name: Fail when the Headlamp tunnel token host_var is missing
  fail:
    msg: >-
      cloudflare_headlamp_tunnel_token is not set. It must come from
      ansible/host_vars/{{ inventory_hostname }}/cloudflare-headlamp-tunnel.yml,
      written by modules/cloudflare-headlamp-tunnel (tofu apply). Run tofu
      apply first.
  when: cloudflare_headlamp_tunnel_token is not defined
```

`fail` deliberately stops the play with a specific, human-readable message
instead of letting a later task error out confusingly (for example, Jinja2
raising `'cloudflare_headlamp_tunnel_token' is undefined` while rendering
the template below, with no explanation of *why* the variable is missing
or what to do about it). Checking preconditions explicitly, near the top
of a role, is good practice whenever a role depends on something — here, a
Terraform-generated `host_vars` file — that normal Ansible execution order
doesn't guarantee exists yet.

---

## Templating a Multi-Document Kubernetes Manifest

```yaml
- name: Render the Headlamp tunnel namespace/Secret/Deployment manifest
  template:
    src: manifest.yml.j2
    dest: /etc/cloudflared-headlamp/manifest.yml
    mode: "0600"
```

```yaml
# templates/manifest.yml.j2 (abridged)
apiVersion: v1
kind: Namespace
metadata:
  name: {{ headlamp_cloudflare_tunnel_namespace }}
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ headlamp_cloudflare_tunnel_secret_name }}
  namespace: {{ headlamp_cloudflare_tunnel_namespace }}
type: Opaque
stringData:
  tunnel-token: "{{ cloudflare_headlamp_tunnel_token }}"
---
apiVersion: apps/v1
kind: Deployment
...
```

A single `.j2` file can contain several YAML documents separated by `---`,
exactly like a plain Kubernetes manifest applied with `kubectl apply -f`.
`template` renders all the Jinja2 (`{{ }}`) placeholders against the
role's variables — here, mostly `defaults/main.yml` values plus the one
secret, `cloudflare_headlamp_tunnel_token`, injected from `host_vars`.
Mode `0600` matters because the rendered file briefly contains that secret
in plain text on disk between being written and being applied.

---

## Idempotent `kubectl apply` Reporting

```yaml
- name: Apply the Headlamp tunnel manifest
  command: >
    /usr/local/bin/k3s kubectl
    --kubeconfig {{ k3s_kubeconfig }}
    apply -f /etc/cloudflared-headlamp/manifest.yml
  register: headlamp_tunnel_apply
  changed_when: "'created' in headlamp_tunnel_apply.stdout or 'configured' in headlamp_tunnel_apply.stdout"
```

`kubectl apply` is already idempotent at the Kubernetes level — applying
the same manifest twice doesn't create duplicate resources. But Ansible's
`command` module has no way to know that on its own; without
`changed_when`, it would report `changed` on *every* run (a `command` task
is always `changed` by default unless told otherwise). Parsing `kubectl`'s
own output — it prints `created` for new resources and `configured` for
updated ones, but prints `unchanged` when nothing differs — lets Ansible's
own idempotency reporting (used by `--check` mode, change summaries, etc.)
agree with what actually happened in the cluster.

---

## Waiting for Rollout

```yaml
- name: Wait for the Headlamp tunnel Deployment to roll out
  command: >
    /usr/local/bin/k3s kubectl
    --kubeconfig {{ k3s_kubeconfig }}
    -n {{ headlamp_cloudflare_tunnel_namespace }}
    rollout status deployment/{{ headlamp_cloudflare_tunnel_deployment_name }} --timeout=180s
  changed_when: false
```

Applying a Deployment manifest only submits the *desired* state — it
returns as soon as the API server accepts it, before any pod has actually
started. `kubectl rollout status` blocks until the Deployment's pods are
actually `Ready` (or the timeout elapses and it exits non-zero), which is
what turns "the manifest was accepted" into "the tunnel connector is
actually running and this Ansible run can be trusted to mean the tunnel is
up." `changed_when: false` because this task only observes cluster state —
it never changes anything itself, so it should never be reported as a
change.

---

## Easy Way To Remember

> `fail` a role early and specifically when a true precondition is
> missing. Render multi-document Kubernetes manifests with `template`
> exactly like plain YAML files. Translate `kubectl`'s own
> created/configured/unchanged vocabulary into Ansible's `changed_when` so
> the two systems' idempotency agree. Follow an `apply` with a `rollout
> status` wait whenever "accepted by the API" isn't the same thing as
> "actually running."
