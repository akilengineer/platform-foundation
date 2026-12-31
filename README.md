# platform-foundation

The shared AWS and CI/CD foundation for my self-service infrastructure platform. It sets up the pieces every application needs, so each application repository doesn't have to build its own:

- **Terraform state storage** in a private, encrypted S3 bucket.
- **Keyless AWS sign-in** for GitHub Actions through OIDC. No AWS access keys are stored in GitHub.
- **IAM roles** for each application, with separate roles for planning and deploying.
- **Reusable pipelines** that validate, scan, plan and apply Terraform, and that test and publish web apps.
- **An AI agent** that turns a GitHub issue into a pull request, but can't approve, merge or deploy it.
- **A cost alert** through AWS Budgets.

## Where it fits

| Repository | Responsibility |
|---|---|
| **`platform-foundation`** (this one) | State storage, AWS access for GitHub Actions, and shared pipelines |
| [`terraform-modules`](https://github.com/akilengineer/terraform-modules) | Versioned Terraform modules for S3 and CloudFront |
| [`backstage-self-service`](https://github.com/akilengineer/backstage-self-service) | Developer portal that generates an application's Terraform as a pull request |
| [`RockPaperScissors`](https://github.com/akilengineer/RockPaperScissors) | The first application running on the platform |

## Repository structure

```text
platform-foundation/
├── .github/dependabot.yml          # Monthly updates for GitHub Actions
├── .github/workflows/
│   ├── lint-workflows.yml          # Checks workflow files on pull requests
│   ├── bootstrap-pipeline.yml      # Pipeline for Terraform/Bootstrap
│   ├── github-roles-pipeline.yml   # Pipeline for Terraform/GitHubRoles
│   ├── terraform-validate.yml      # Reusable: format and validate
│   ├── terraform-security.yml      # Reusable: TFLint, Trivy and Gitleaks
│   ├── terraform-deploy.yml        # Reusable: plan and apply
│   ├── web-app-checks.yml          # Reusable: lint and test a web app
│   ├── web-app-deploy.yml          # Reusable: publish a web app
│   └── ai-agent.yml                # Reusable: turn an issue into a pull request
├── Terraform/
│   ├── Bootstrap/                  # State bucket, OIDC provider and budget
│   └── GitHubRoles/                # IAM roles and policies
├── .tflint.hcl
└── .trivyignore
```

Bootstrap comes first, because the state bucket and OIDC provider must exist before anything else can use them. GitHubRoles builds on both.

## How a change is deployed

```mermaid
flowchart LR
    A[Pull request] --> B[Validate and<br/>security scan]
    B --> C[Merge to main]
    C --> D[Validate and scan again,<br/>then plan]
    D --> E{Approve<br/>production}
    E --> F[Apply the<br/>saved plan]
```

1. A pull request runs the validation and security checks.
2. Merging to `main` runs them again, then creates a Terraform plan with a **read-only** role.
3. The plan is encrypted and saved. The pipeline waits for approval on the `production` environment.
4. After approval, the **deploy** role applies exactly the plan that was reviewed.

Each pipeline runs only when files it covers change. Both can also be started by hand from the **Actions** tab, with a choice of `validate`, `security`, `plan` or `deploy`.

## Reusable workflows

| Workflow | What it does | Time limit |
|---|---|---|
| `terraform-validate.yml` | `terraform fmt` and `terraform validate` | 10 minutes |
| `terraform-security.yml` | TFLint, Trivy and Gitleaks | 15 minutes |
| `terraform-deploy.yml` | Plan, then apply when `apply` is `true` | 15 minutes to plan, 60 to apply |
| `web-app-checks.yml` | Runs the app's `npm run lint` and `npm test` | 10 minutes |
| `web-app-deploy.yml` | Uploads the site to S3, clears the CloudFront cache and checks the live page | 15 minutes |
| `ai-agent.yml` | Claude makes the change described in an issue, then the agent opens a pull request | 15 minutes to write, 5 to open |

`terraform-deploy.yml` accepts these settings:

| Input | Required | Default |
|---|---|---|
| `working_directory` | Yes | |
| `terraform_version` | No | `1.10.0` |
| `aws_region` | No | `us-east-1` |
| `apply` | No | `false` |
| `var_file` | No | |
| `oidc_provider_arn` | No | |

| Secret | Required | Purpose |
|---|---|---|
| `AWS_ROLE_ARN` | Yes | Deploy role, used only by the apply job |
| `AWS_PLAN_ROLE_ARN` | No | Read-only role for the plan job. Without it, the plan uses the deploy role |
| `PLAN_ENCRYPTION_KEY` | Yes | Encrypts the saved plan between the two jobs |
| `BUDGET_ALERT_EMAIL` | No | Only used by Bootstrap |

`web-app-checks.yml` has two optional inputs, `working_directory` (default `.`) and `node_version` (default `22`).

`web-app-deploy.yml` needs the `AWS_ROLE_ARN` secret and accepts these settings:

| Input | Required | Default |
|---|---|---|
| `site_directory` | Yes | |
| `bucket` | Yes | |
| `domain` | Yes | |
| `aws_region` | No | `us-east-1` |

It waits for approval on the `production` environment. The upload makes the bucket match `site_directory`, so files that are not in that folder are removed from the bucket.

## AI agent

`ai-agent.yml` keeps the AI and the key that can push code in separate jobs:

1. **Write the Change.** Claude reads the issue and edits files. This job can only read the repository, and Claude has no terminal or web access. The result is saved as a patch.
2. **Check and Open Pull Request.** This job has no AI in it. It stops if the patch changes anything outside the allowed folder. Otherwise, it signs in as the agent's GitHub App and opens a pull request.

It has one required input, `allowed_directory`: the only folder the agent may change.

An application needs these before it can use the agent:

- **A GitHub App** installed on the repository, with read and write access to Contents and Pull requests, and no access to Workflows.
- **An `agent` environment** that allows only the `main` branch, with the `AGENT_PRIVATE_KEY` and `CLAUDE_CODE_OAUTH_TOKEN` secrets and the `AGENT_CLIENT_ID` variable.
- **A ruleset on `main`** that requires passing checks and approval from a code owner, and a `CODEOWNERS` file. Without these, the agent could merge its own pull requests.
- **An `agent` label** and a workflow that starts the agent. Copy [`agent-pipeline.yml`](https://github.com/akilengineer/RockPaperScissors/blob/main/.github/workflows/agent-pipeline.yml) from `RockPaperScissors`. It must pass both secrets by name, or they arrive empty.

[`gate-tests.yml`](https://github.com/akilengineer/RockPaperScissors/blob/main/.github/workflows/gate-tests.yml) in `RockPaperScissors` uses the agent's own account to check that these limits hold.

## Adding an application

Some steps are still manual.

**1. Add the repository** to `Terraform/GitHubRoles/repository-config.tfvars`. The key must match the repository name exactly, and the role name must look like `github-<name>-deploy-role`:

```hcl
application = {
  MyApp = {
    role_name       = "github-myapp-deploy-role"
    github_owner_id = "<owner ID>"
    repository_id   = "<repository ID>"
  }
}
```

To find the two IDs:

```bash
gh api repos/<owner>/<repository> --jq '{github_owner_id: .owner.id, repository_id: .id}'
```

Once merged and approved, the pipeline creates a deploy role and a matching plan role.

**2. Create a `production` environment** in the application repository. It must have a required reviewer and allow only the `main` branch. This is the only approval before Terraform applies changes.

**3. Add the secrets** to the application repository: `AWS_ROLE_ARN`, `AWS_PLAN_ROLE_ARN` and `PLAN_ENCRYPTION_KEY`. To create the encryption key:

```bash
openssl rand -base64 32 | tr -d '\n' | gh secret set PLAN_ENCRYPTION_KEY -R <owner>/<repository>
```

**4. Add the pipeline.** Copy [`terraform-pipeline.yml`](https://github.com/akilengineer/RockPaperScissors/blob/main/.github/workflows/terraform-pipeline.yml), `.tflint.hcl` and `.trivyignore` from `RockPaperScissors`, then change the names to match the new application.

**5. Use matching names in the application's Terraform.** Its roles can only reach these, so other names fail with `AccessDenied`:

| Resource | Name |
|---|---|
| Website bucket | `<repository name in lowercase>-s3` |
| State key | `<repository name>/...`, in its original case or lowercase |

**6. Add the app pipeline, for a web app.** Copy [`app-pipeline.yml`](https://github.com/akilengineer/RockPaperScissors/blob/main/.github/workflows/app-pipeline.yml) from `RockPaperScissors` and set the folder, bucket and domain. The app needs a `package.json` with `lint` and `test` scripts, and a committed `package-lock.json`. Its Terraform must be applied first, so that the bucket and CloudFront distribution exist.

## Security

- **Short-lived credentials.** GitHub Actions signs in to AWS through OIDC on every run.
- **Trust is tied to IDs, not names.** Roles check GitHub's numeric owner and repository IDs, so a renamed or recreated repository can't take over a role.
- **Planning can't change anything.** Plan roles are read-only. Deploy roles work only from the `production` environment.
- **Applications are separated.** Each role can reach only its own state and its own website bucket.
- **Plans are encrypted.** A saved plan includes a copy of the Terraform state, and artifacts in a public repository can be downloaded by any signed-in GitHub user.
- **Actions are pinned** to commit SHAs, so a moved tag can't change the code that runs. Dependabot opens a pull request each month when there are new versions.
- **The AI agent is limited by permissions, not only by its prompt.** It has no AWS access, can't edit workflows and can't approve its own work.
- **The state bucket** is private, versioned, encrypted and HTTPS-only, and Terraform is blocked from deleting it.

## Known limitations (This is an ongoing project)

- Everything runs in one AWS account. Separate accounts per environment would isolate applications better.
- Route 53, CloudFront and ACM permissions cover the whole account, not just one application's resources.
- The foundation role can read the state bucket's settings and the budget but not change them, so an administrator must apply those changes to Bootstrap too.
- Plans run after merging, not on pull requests.
- The AI agent signs in to Claude with a stored token from a personal plan. Short-lived credentials would be safer.
- Adding an application still takes the manual steps above.
