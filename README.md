# platform-foundation

The shared AWS and CI/CD foundation for my self-service infrastructure platform. It sets up the pieces every application needs, so each application repository doesn't have to build its own:

- **Terraform state storage** in a private, encrypted S3 bucket.
- **Keyless AWS sign-in** for GitHub Actions through OIDC. No AWS access keys are stored in GitHub.
- **IAM roles** for each application, with separate roles for planning and deploying.
- **Reusable pipelines** that validate, scan, plan and apply Terraform.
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
├── .github/workflows/
│   ├── pr-checks.yml               # Checks every pull request
│   ├── bootstrap-pipeline.yml      # Pipeline for Terraform/Bootstrap
│   ├── github-roles-pipeline.yml   # Pipeline for Terraform/GitHubRoles
│   ├── terraform-validate.yml      # Reusable: format and validate
│   ├── terraform-security.yml      # Reusable: TFLint, Trivy and Gitleaks
│   ├── terraform-deploy.yml        # Reusable: plan and apply
│   ├── web-app-checks.yml          # Reusable: lint and test a web app
│   └── web-app-deploy.yml          # Reusable: publish a web app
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

1. Every pull request lints the workflows, and validates and scans both Terraform folders.
2. Merging to `main` runs them again, then creates a Terraform plan with a **read-only** role.
3. The plan is encrypted and saved. The pipeline waits for approval on the `production` environment.
4. After approval, the **deploy** role applies exactly the plan that was reviewed.

After a merge, each pipeline runs only when files it covers change. Both can also be started by hand from the **Actions** tab, with a choice of `validate`, `security`, `plan` or `deploy`.

## Reusable workflows

| Workflow | What it does | Time limit |
|---|---|---|
| `terraform-validate.yml` | `terraform fmt` and `terraform validate` | 10 minutes |
| `terraform-security.yml` | TFLint, Trivy and Gitleaks | 15 minutes |
| `terraform-deploy.yml` | Plan, then apply when `apply` is `true` | 15 minutes to plan, 60 to apply |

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

## Security

- **Short-lived credentials.** GitHub Actions signs in to AWS through OIDC on every run.
- **Trust is tied to IDs, not names.** Roles check GitHub's numeric owner and repository IDs, so a renamed or recreated repository can't take over a role.
- **Planning can't change anything.** Plan roles are read-only. Deploy roles work only from the `production` environment.
- **Applications are separated.** Each role can reach only its own state and its own website bucket.
- **Plans are encrypted.** A saved plan includes a copy of the Terraform state, and artifacts in a public repository can be downloaded by any signed-in GitHub user.
- **Actions are pinned** to commit SHAs, so a moved tag can't change the code that runs.
- **The state bucket** is private, versioned, encrypted and HTTPS-only, and Terraform is blocked from deleting it.

## Known limitations (This is an ongoing project)

- Everything runs in one AWS account. Separate accounts per environment would isolate applications better.
- Route 53, CloudFront and ACM permissions cover the whole account, not just one application's resources.
- The foundation role can read the state bucket's settings and the budget but not change them, so an administrator must apply those changes to Bootstrap too.
- Plans run after merging, not on pull requests.
- Adding an application still takes the manual steps above.
