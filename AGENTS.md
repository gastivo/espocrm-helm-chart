# AGENTS.md

Helm chart for EspoCRM (public repo, MIT). No ticket ids in commits, PR titles or PR bodies.

## Chart version

Every change under `templates/`, `values.yaml`, `scripts/`, `config/` needs a new `version` in `Chart.yaml` (patch for fixes, minor for new features or changed defaults). A published version is immutable.
When `version` changes, update in the same PR:

- `README.md`: the `--version` in the install command
- `appVersion` and `image.tag` in `values.yaml` only when the EspoCRM version changes

## Releases

Tag `v<version>` and the GitHub Release are created by the build workflow after the chart was pushed to GHCR.
