# FeiChuan Toolbox Kumiryo Templates

Versioned, data-only Kumiryo settings templates for FeiChuan Toolbox.

The Windows application owns parsing, schema validation, target-version adapters, user preview, and transactional application. This repository carries template data so reviewed rule/value updates can ship without rebuilding the application. A new Kumiryo format or a new field with new behavior still requires a compatible application update.

## Catalog

- Catalog schema: 1
- Channel: stable
- Current revision: 2
- Supported client versions: 0.2.4, 0.2.5, and 0.2.6
- Signature: detached ECDSA P-256/SHA-256 in `catalog.json.sig`
- Application-pinned public key: `catalog-public-key.pem`

The app verifies the catalog signature, each template SHA-256, its target version, and the existing strict template validation before caching. User-captured/imported templates remain user-owned. The app applies a template only after showing the existing preview and receiving confirmation.

## Download paths

The application tries these signed-content endpoints in order and falls back when a host is unavailable:

1. [GitHub raw](https://raw.githubusercontent.com/lizhengyi3003/FeiChuan-Toolbox-Kumiryo-Templates/main/catalog.json)
2. [GitHub repository raw route](https://github.com/lizhengyi3003/FeiChuan-Toolbox-Kumiryo-Templates/raw/refs/heads/main/catalog.json)
3. [jsDelivr GitHub mirror](https://cdn.jsdelivr.net/gh/lizhengyi3003/FeiChuan-Toolbox-Kumiryo-Templates@main/catalog.json)

The detached signature and template files use the same base URL and paths from the catalog. A mirror is accepted only when the signature and hashes verify. These are alternate delivery paths for the same public repository, not independent repositories.

## Maintainer workflow

1. Edit only the relevant data-only template in `templates/kumiryo`.
2. Recompute that asset's SHA-256 in `catalog.json` and increment `sequence`.
3. Sign the exact catalog bytes with the offline maintainer key using `./tools/Sign-TemplateCatalog.ps1`.
4. Run `./tools/Test-TemplateCatalog.ps1`, then submit a pull request. The Windows CI verifies the signature, version coverage and asset hashes.
5. Merge the reviewed catalog change. The application reads the signed `main` catalog without requiring a new application build.

The private key is stored at `%LOCALAPPDATA%\FeiChuanToolbox\keys\kumiryo-template-catalog-private.pem` on the publishing workstation and is not included in this repository. Back it up securely. The public key is pinned in the application. Replacing the key requires a coordinated application update.

## Updating templates

1. Edit the target-version JSON files under `templates/kumiryo`. Do not copy a whole local preferences file. Keep accounts, subscriptions, credentials, device identifiers, private endpoints, and personal routing rules out of public templates.
2. Update each template SHA-256 in `catalog.json` and increment its monotonic `sequence`.
3. Run `tools/Sign-TemplateCatalog.ps1` with the maintainer's private key stored outside Git.
4. Run `tools/Test-TemplateCatalog.ps1`. Open a pull request and review the JSON diff. CI validates the signed catalog and all referenced files.
5. Merge the pull request. No application build is needed for data-only changes that use supported fields and behavior.

Never commit or upload the private signing key. If the key is lost or compromised, publishing under a replacement key requires an application update to pin the new public key.

## Mirrors

- `https://raw.githubusercontent.com/lizhengyi3003/FeiChuan-Toolbox-Kumiryo-Templates/main/`
- `https://github.com/lizhengyi3003/FeiChuan-Toolbox-Kumiryo-Templates/raw/refs/heads/main/`
- `https://cdn.jsdelivr.net/gh/lizhengyi3003/FeiChuan-Toolbox-Kumiryo-Templates@main/`

See the application repository for architecture, release and security policies.


## 项目维护

[开发与自动化约定](docs/DEVELOPMENT.md) · [项目导航](https://github.com/lizhengyi3003)
