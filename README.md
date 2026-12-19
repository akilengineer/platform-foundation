# Backstage: Self-Service Infrastructure Provisioning

## What is Backstage?

[Backstage](https://backstage.io/) is an open-source framework originally created by Spotify for building internal developer portals (IDPs).

An internal developer portal provides developers with a centralized place to discover software, access documentation, and create new applications using standardized templates.

For this project, Backstage serves as the self-service entry point for provisioning infrastructure on AWS.

Rather than requiring a developer to manually configure Terraform files or go through the process of requesting the infrastructure from the Platform/DevOps team, the developer can use a Backstage template to generate the required infrastructure configuration and submit it to an application repository through a GitHub pull request.


## How Backstage Works

This implementation uses two core Backstage capabilities:

- **Software Catalog:** Provides a centralized registry of software components and their associated repositories.
- **Software Templates (Scaffolder):** Provides a self-service workflow that generates application and infrastructure configuration from predefined templates.

### Provisioning workflow

1. A developer accesses the Backstage portal.
2. The developer selects the static website template.
3. Backstage collects the required application information.
4. The Scaffolder generates Terraform configuration using the predefined template files.
5. Backstage publishes the generated configuration to a feature branch in the selected GitHub repository.
6. A pull request is opened for review.
7. Once merged, the application's GitHub Actions pipeline handles Terraform validation, security scanning, planning, approval, and deployment.

## How Backstage Is Configured

Backstage is composed of a frontend, backend, and plugins. The configuration files determine which integrations, features, and workflows are available.

The following sections explain some of the key files used to configure this implementation.

### 1. app-config.yaml — Main Configuration

`backstage/app-config.yaml` defines how the Backstage instance operates and which external integrations and resources it uses.

**GitHub integration**

The GitHub integration allows Backstage to communicate with GitHub.

```yaml
integrations:
  github:
    - host: github.com
      token: ${GITHUB_TOKEN}
```

The GitHub token is supplied through an environment variable rather than being stored directly in the configuration file.

The token is stored in `backstage/.env`, which is excluded from version control through `.gitignore`.

This allows the Scaffolder to publish branches and create pull requests.

**Software Catalog locations**

The catalog configuration tells Backstage where to find software components and templates.

```yaml
catalog:
  locations:
    - type: url
      target: https://raw.githubusercontent.com/akilengineer/RockPaperScissors/main/catalog-info.yaml

    - type: file
      target: ../../templates/static-website/template.yml
      rules:
        - allow: [Template]
```

There are two different catalog locations:

- The URL location loads the RockPaperScissors application's `catalog-info.yaml` from GitHub.
- The file location loads the static website template into Backstage.

The `allow: [Template]` rule ensures that the local file is registered as a template.

**Backend URL reading permissions**

```yaml
backend:
  reading:
    allow:
      - host: raw.githubusercontent.com
```

Backstage restricts which external hosts its backend can read from.

Adding `raw.githubusercontent.com` allows the catalog to retrieve the application's catalog definition from GitHub.

**Database and authentication**

For this proof of concept, the configuration uses SQLite in memory and Backstage's guest authentication provider.

```yaml
backend:
  database:
    client: better-sqlite3
    connection: ':memory:'

auth:
  providers:
    guest: {}
```

This keeps the local development environment simple and avoids requiring an external database or authentication provider.

Guest authentication is appropriate for this single-user proof of concept, but a production implementation would require proper authentication and access controls.

### 2. packages/backend/src/index.ts — Backend Plugins

Backstage uses a plugin-based architecture. The backend entry point registers the plugins responsible for providing the functionality used by the portal.

Some of the plugins enabled in this project include:

| Plugin | Purpose |
|---|---|
| `plugin-catalog-backend` | Provides Software Catalog functionality |
| `plugin-scaffolder-backend` | Executes software template workflows |
| `plugin-scaffolder-backend-module-github` | Provides GitHub publishing actions |
| `plugin-auth-backend-module-guest-provider` | Enables guest authentication |
| `plugin-permission-backend-module-allow-all-policy` | Allows requests without permission restrictions |

One particularly important plugin is `plugin-scaffolder-backend-module-github`.

It provides the `publish:github:pull-request` action used by the static website template.

Without this integration, Backstage could generate the Terraform configuration but would not have the GitHub publishing action required to open the pull request.

### 3. templates/static-website/template.yml — Software Template

This file defines the self-service workflow.

It contains two important components:

- Parameters: Define the information collected from the developer.
- Steps: Define the actions Backstage performs after the form is submitted.

**Input validation and repository selection**

The template uses Backstage's built-in UI fields to provide a more controlled user experience.

```yaml
application_name:
  ui:field: EntityNamePicker

repoUrl:
  ui:field: RepoUrlPicker
  ui:options:
    allowedHosts:
      - github.com
    allowedOwners:
      - akilengineer
```

`EntityNamePicker` validates the application name using Backstage's entity naming conventions.

`RepoUrlPicker` provides a repository selector and restricts repository selection to GitHub repositories owned by the specified GitHub account.

**Step 1: Generate Terraform configuration**

The first Scaffolder action uses `fetch:template`.

```yaml
- id: fetch-base
  action: fetch:template
  input:
    url: ./content
    targetPath: terraform
    templateFileExtension: .nunjucks
    values:
      application_name: ${{ parameters.application_name }}
```

This action takes the contents of `templates/static-website/content/` and generates the Terraform configuration in the application's `terraform/` directory.

The `templateFileExtension: .nunjucks` setting is important.

It tells Backstage to process files ending in `.nunjucks` as templates, replacing their placeholders with the values supplied by the developer.

Other files, such as `main.tf` and `route53.tf`, are copied without modification.

This allows reusable Terraform configuration to remain separate from application-specific values.

**Step 2: Publish a GitHub pull request**

After generating the Terraform configuration, the next action uses `publish:github:pull-request`.

```yaml
- id: publish-pr
  action: publish:github:pull-request
  input:
    repoUrl: ${{ parameters.repoUrl }}
    branchName: feature/static-website-${{ parameters.application_name }}
    targetBranchName: main
```

This action publishes the generated files to a feature branch and opens a pull request against `main`.

Using a pull request instead of pushing directly to the main branch allows the generated infrastructure configuration to be reviewed before deployment.

It also allows the application's CI/CD pipeline to run its validation and security checks.

### 4. content/ — Terraform Template Files

The `content/` directory contains the Terraform configuration that Backstage generates for each application.

Most Terraform files are copied as-is, while files ending in `.nunjucks` contain application-specific placeholders.

Two important examples are:

**backend.tf.nunjucks**

```hcl
key          = "${{ values.application_name }}/terraform.tfstate"
use_lockfile = true
```

This configures a unique Terraform state key for each application.

For example, an application named `my-website` receives:

```text
my-website/terraform.tfstate
```

This keeps application state separated while allowing the applications to use the shared Terraform state infrastructure.

**terraform.tfvars.nunjucks**

```hcl
application_name = "${{ values.application_name }}"
domain_name      = "${{ values.domain_name }}"
```

This file injects application-specific values into the generated Terraform configuration.

The remaining Terraform files reference the shared, versioned Terraform modules maintained in the `terraform-modules` repository.

## How Backstage Connects to the Other Repositories

Backstage is the entry point, but it is only one component of the overall platform.

Each repository has a separate responsibility:

| Repository | Responsibility |
|---|---|
| `backstage-self-service` | Provides the developer portal and infrastructure templates |
| `RockPaperScissors` (App repo) | Contains application code, generated Terraform, and application deployment workflows |
| `terraform-modules` | Maintains reusable, versioned Terraform modules |
| `platform-foundation` | Provides shared CI/CD workflows, GitHub OIDC/IAM configuration, and foundational AWS setup |

This separation allows the portal, application infrastructure, reusable modules, and platform automation to evolve independently.

## Current Implementation and Limitations

This is a proof of concept designed to demonstrate a self-service infrastructure provisioning workflow.

Current implementation details:

- Backstage runs locally, with the frontend on port `3000` and backend on port `7007`.
- SQLite runs in memory.
- Guest authentication is enabled.
- Permissions use an allow-all policy.
- GitHub access uses a personal access token supplied through an environment variable.

Some onboarding steps are still manual. For a new application, the platform's GitHub repository configuration, IAM roles, repository secrets, production environment, and reusable pipeline workflow must be configured before deployment.

A future improvement would be to extend the Scaffolder template to automate more of these onboarding steps.

For a production implementation, authentication, permissions, secrets management, and Backstage hosting would also need to be strengthened.```
