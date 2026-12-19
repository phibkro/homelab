# Workstation and server migration preview

This draft proposes two primary machines. The workstation is a KDE-first
NixOS client with Hyprland available at login. A separate headless NixOS server
runs the workloads that should survive a workstation reboot. Project toolchains
and delivery workflows belong in the repositories that use them.

## Host roles

| Concern | Current source | Proposed placement |
| --- | --- | --- |
| Interactive desktop | Workstation and Adelie offer graphical sessions | Workstation on NixOS Stable. Plasma is the default session and Hyprland is selectable. |
| Operator applications | Workstation Home Manager mixes session and application imports | Compose development, productivity, gaming, digital creativity and media capabilities independently of the desktop session, using NixOS modules for system capabilities and Home Manager for user applications. |
| SSD-local applications | Adelie runs Radicale, Miniflux and Vaultwarden natively | Adelie is the candidate headless server. Start with a disposable Radicale MicroVM, then decide workload placement service by service. |
| Media, storage and backups | Workstation owns GPU/media services, Samba, IronWolf and OneTouch | Move always-on workloads and their data together where the server has the required hardware. Keep interactive gaming and creative tools on the workstation. Decide GPU-dependent placement after checking server capacity. |
| DNS, ingress, network access and monitoring | Pi is the Ansible-managed appliance | Keep the Pi during transition. Candidate two-machine layout runs DNS, ingress and subnet routing on the server host so they can start before the guests. Decide where independent outage monitoring lives and what network access must survive a server outage. |

The [host inventory](../../src/inventory/hosts.nix) is the source for current
placement and hardware. Adelie is a candidate because it already runs the
application tier. Disk fit, GPU, storage capacity and recovery access still
need operator verification.

## Repository composition

| Layer | Where it belongs | Responsibility |
| --- | --- | --- |
| Operator | [`src/users/nori/`](../../src/users/nori/) | Identity, preferences and host-specific Home Manager composition |
| Suites | [`src/profiles/home/`](../../src/profiles/home/) and [`src/profiles/desktop/nixos/`](../../src/profiles/desktop/nixos/) | Reusable capability groups. The new workstation application suite composes existing productivity, communication, research, audio and video modules. |
| Presentation | Desktop NixOS modules and Home Manager session modules | Plasma and Hyprland own session-specific shell, bindings and portals. Shared applications can be selected independently. |
| Workloads | [`src/services/`](../../src/services/) | Service behavior and in-guest state locations. Manifests retain endpoint and placement intent. |
| Native and MicroVM realization | [`src/infra/`](../../src/infra/) and service adapters | Host and guest assembly. Each realization supplies listener reachability, storage mounts, credentials, hardening and backup wiring. Keep Proxmox as a later implementation option. |
| Cross-host facts | [`src/inventory/`](../../src/inventory/) | Host identity, workload placement, datasets and backup policy. |

Reuse these boundaries before moving directories. Introduce a cross-backend
interface once a second deployment backend exposes an actual shared contract.

### First example on the client

The draft makes the workstation import its application suite and Hyprland
session separately. The next workstation change can select Plasma by default
at the existing login boundary and keep Hyprland alongside it. Split any
session-specific tools out of the shared Wayland profile as part of that test.

Treat the Stable pin as a separate compatibility job. Build the candidate
NixOS and Home Manager generations with matching inputs, retain both state
versions unless an intentional migration requires changing them, and verify
the GPU, portals, audio, login and common apps in both sessions. Keep a
bootable known-good generation and a separate recovery path for user data.

### First example on the server

The draft splits Radicale's NixOS workload module from its native adapter.
The workload owns CalDAV/CardDAV, htpasswd auth and the local state layout.
The adapter owns the host listener, service hardening and Restic inclusion.
The manifest continues selecting the existing native service on Adelie.

The corresponding MicroVM host composition would start with this shape. Use a
disposable guest with synthetic data for the first test and choose guest
networking, state volume and backup transport before wiring it to the lab.

```nix
{ inputs, ... }:
{
  imports = [ inputs.microvm.nixosModules.host ];

  microvm.vms.radicale-preview = {
    autostart = false;
    config = {
      imports = [ ../../services/radicale/workload.nix ];
      services.radicale.settings.server.hosts = [ "127.0.0.1:5232" ];
    };
  };
}
```

This sketch assumes a module under `src/infra/adelie/`. Guest system settings
and resource sizing are part of the next branch. The host module and guest
composition follow the [MicroVM.nix declarative deployment model](https://microvm-nix.github.io/microvm.nix/declarative.html).

Before a live cutover, give the guest dedicated persistent storage for
`/var/lib/radicale`, scope its listener and firewall to the intended ingress,
and verify the guest's service hardening. Require the state mount before the
service can start. Restore a Radicale backup into a
disposable guest and exercise authenticated create, edit and sync. Verify that
a guest rebuild leaves the restored collections readable and that a fresh
guest backup can be restored. Keep backend volume layout, bridging, firewall,
snapshot orchestration and credential delivery at the deployment boundary.

## Project lifecycle

| Phase | Project owns | Homelab owns |
| --- | --- | --- |
| Development | `devShells`, `flake.lock`, `.envrc` and project-local tooling | Editor, Git, direnv and general operator tools |
| Test and build | `checks`, `packages` and `apps` where useful | Machine resources and any shared build infrastructure |
| CI and delivery | Workflow definitions, release artifacts and versioned deployment interface | Only the infrastructure integrations it runs |
| Runtime | The service module or image and its application contract | Selected version, placement, state, credentials, ingress, monitoring and backups |

Projects can introduce `nix/development.nix`, `nix/checks.nix` or
`nix/service.nix` as they grow. Move project-specific tools when the project
has a working shell and CI job for the same operation.

## Migration order

1. **Review the boundaries.** The draft makes two code extractions. Verify that
   workstation application imports and native Radicale configuration evaluate
   identically across the change. Run the path-coherence checks and fast Nix
   checks on the PR.
2. **Preview the client.** Build and test the Stable Plasma-first client with
   Hyprland available. Keep desktop selection separate from server changes.
3. **Preview the server.** Boot the disposable Radicale guest, rehearse the
   restore, and test server operation during a workstation reboot. Check that
   independent backup storage is reachable with the workstation powered off.
4. **Move one workload at a time.** Quiesce the source writer, take and verify
   a final backup, restore into the guest, and validate the existing client
   endpoint. Keep the source stopped during validation. If the guest has
   accepted writes, reconcile those changes before restoring the old route.
   Measure workload capacity and move storage and backup ownership before
   removing the corresponding services from the workstation.
5. **Review the Pi separately.** Exercise replacement DNS, HTTPS, auth,
   tailnet access, alert delivery and recovery with the workstation offline.
   Decide how ingress and alerting should behave during server maintenance
   before changing the Pi's role or retiring it.
