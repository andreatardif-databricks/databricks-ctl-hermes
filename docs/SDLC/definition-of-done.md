# Definition of Done

- All deployments handled through CI/CD: Code, infrastructure (Terraform), and data assets are deployed using automated pipelines to ensure repeatability and reduce human error.
- Code reviewed and approved: Every change must be reviewed by at least one peer who understands the context to ensure correctness, readability, and adherence to standards. Anything that goes to git, needs PR to be approved and merged
- Security and compliance checks passed: Sensitive data (e.g., PII) is properly tagged, masked, or encrypted according to company standards.
- Deployed to the latest/highest available environment: The code or pipeline is running in the environment agreed upon and is functional.
- Product sign-off received: The relevant PM has validated that the output meets their needs.
- Unit & integration tests (where applicable) & data quality checks are implemented and passing
- Appropriate documentation created or updated: The purpose, inputs, outputs, owner, and runbook of the pipeline or dataset are recorded in a shared place. Preferably in codebase including READMEs
- Spikes should result in a POC and/or documentation (Rubric, or ADR etc)
