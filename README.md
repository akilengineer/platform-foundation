# platform-foundation

Repository for foundational AWS infrastructure.

## Overview

The Platform Foundation repository provides reusable infrastructure foundations and deployment automation for managing AWS resources through Terraform and GitHub Actions.

The goal of this project is to establish a secure, modular, and maintainable foundation that can support multiple application repositories without duplicating infrastructure configuration or CI/CD logic.

Infrastructure provisioning is managed through Terraform, while GitHub Actions handles validation, security scanning, Terraform planning, and deployment.

## Architecture

The platform foundation is designed around the following components:

- **AWS S3:** Remote Terraform state storage.
- **AWS IAM:** Identity and access management for infrastructure deployments.
- **GitHub OIDC:** Keyless authentication between GitHub Actions and AWS.
- **Terraform:** Infrastructure as Code.
- **GitHub Actions:** CI/CD automation.
- **AWS Budgets:** Cost monitoring and alerts.

## High-Level Workflow

1. Developers make infrastructure changes in a feature branch.
2. GitHub Actions validates Terraform configuration.
3. Security checks analyze the infrastructure configuration.
4. Terraform generates an execution plan.
5. Changes are reviewed before deployment.
6. Approved changes are applied through GitHub Actions.
7. Terraform state is maintained remotely in Amazon S3.

## Repository Structure

```text
platform-foundation/
│
├── terraform/
│   ├── bootstrap/
│   │   ├── main.tf
│   │   ├── backend.tf
│   │   ├── providers.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   └── versions.tf
│   │
│   └── github-roles/
│       └── terraform/
│           ├── main.tf
│           ├── backend.tf
│           ├── providers.tf
│           ├── variables.tf
│           ├── outputs.tf
│           └── versions.tf
│
├── .github/
│   └── workflows/
│       ├── terraform-pipeline.yml
│       ├── terraform-validate.yml
│       ├── terraform-security.yml
│       └── terraform-deploy.yml
│       └── bootstrap-pipeline-deploy.yml
│       └── github-roles.yml
│
├── .tflint.hcl
├── .trivyignore
└── README.md
```
