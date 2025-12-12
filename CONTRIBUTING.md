# Contributing to EKS IAM Hands-On

First off, thank you for considering contributing to this project! It's people like you that make this such a great resource for the community.

## How Can I Contribute?

### Reporting Bugs

Before creating bug reports, please check the existing issues to avoid duplicates. When creating a bug report, include as many details as possible:

- **Use a clear and descriptive title**
- **Describe the exact steps to reproduce the problem**
- **Provide specific examples** (code snippets, commands, etc.)
- **Describe the behavior you observed** and what you expected
- **Include your environment details**:
  - Terraform version
  - AWS CLI version
  - kubectl version
  - AWS region
  - Operating system

### Suggesting Enhancements

Enhancement suggestions are tracked as GitHub issues. When creating an enhancement suggestion:

- **Use a clear and descriptive title**
- **Provide a detailed description** of the suggested enhancement
- **Explain why this enhancement would be useful**
- **Provide examples** of how it would work

### Pull Requests

1. Fork the repo and create your branch from `main`
2. If you've added code, ensure it follows the existing patterns
3. Test your changes thoroughly
4. Update documentation as needed
5. Write a clear commit message

## Development Guidelines

### Terraform Code Style

- Use consistent formatting: `terraform fmt -recursive`
- Add comments for complex logic
- Use variables for configurable values
- Include sensible defaults
- Add validation rules where appropriate

Example:
```hcl
variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "demo-eks-cluster"

  validation {
    condition     = length(var.cluster_name) <= 100
    error_message = "Cluster name must be 100 characters or less."
  }
}
```

### Documentation Style

- Use clear, concise language
- Include code examples
- Add architecture diagrams where helpful
- Follow the existing structure
- Test all commands before documenting them

### Testing Checklist

Before submitting a PR, ensure:

- [ ] Code runs without errors
- [ ] Terraform validate passes
- [ ] Terraform plan shows expected changes
- [ ] Documentation is updated
- [ ] Examples are tested
- [ ] No sensitive data is included

## Project Structure

```
.
├── scenario-X-name/
│   ├── main.tf           # Main Terraform configuration
│   ├── variables.tf      # Variable definitions
│   ├── outputs.tf        # Output definitions
│   └── README.md         # Scenario-specific documentation
├── lambda-app/           # Sample application
├── BLOG_POST.md          # Main blog content
├── README.md             # Repository overview
└── QUICK_START.md        # Getting started guide
```

## Commit Message Guidelines

Use conventional commits:

- `feat:` New feature
- `fix:` Bug fix
- `docs:` Documentation changes
- `refactor:` Code refactoring
- `test:` Adding tests
- `chore:` Maintenance tasks

Examples:
```
feat: add namespace-scoped access policy example
fix: correct OIDC provider thumbprint
docs: update troubleshooting section
```

## Adding New Scenarios

If you want to add a new scenario:

1. Create a new directory: `scenario-X-name/`
2. Include all Terraform files
3. Add a comprehensive README.md
4. Update the main README.md
5. Add a section to BLOG_POST.md (optional)
6. Test thoroughly

### Scenario README Template

```markdown
# Scenario X: Title

## Overview
Brief description

## What You'll Learn
- Point 1
- Point 2

## Architecture
[Diagram or ASCII art]

## Prerequisites
- Requirement 1
- Requirement 2

## Usage
Step-by-step instructions

## Key Components
Explanation of important parts

## Testing
How to verify it works

## Cleanup
How to destroy resources
```

## Code of Conduct

### Our Pledge

We are committed to providing a welcoming and inspiring community for all.

### Our Standards

**Positive behavior includes:**
- Being respectful and inclusive
- Gracefully accepting constructive criticism
- Focusing on what is best for the community
- Showing empathy towards others

**Unacceptable behavior includes:**
- Harassment of any kind
- Trolling or insulting comments
- Publishing private information
- Other unprofessional conduct

## Questions?

Don't hesitate to ask questions by:
- Opening an issue
- Starting a discussion
- Reaching out on social media

## Recognition

Contributors will be recognized in:
- GitHub contributors page
- Special mentions in releases
- Community showcases

Thank you for contributing! 🎉
