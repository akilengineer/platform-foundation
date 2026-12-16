github_org               = "akilengineer"
terraform_state_bucket   = "project-foundation-tfstate"

# Foundation repository
foundation_repository    = "platform-foundation"
github_owner_id          = "108893749"
foundation_repository_id = "1492176154"

# Application repositories
application = {
  RockPaperScissors = {
    role_name       = "github-rps-deploy-role"
    github_owner_id = "108893749"
    repository_id   = "097099498"
  }
}