# ConvoSim Lambda Deployment Checklist

**Prepared for:** App Team, Data Science, Data Engineering Review  
**Date:** February 2, 2026  
**Ticket:** DATA-1734

---

## Purpose

This document outlines the deployment status and checklist for ConvoSim Lambda in both dev and prod environments. Use this to verify all components are ready before going live.

---

## Dev Environment (ctl-dev)

### Model Registration
- [ ] texter_simulator model registered in Unity Catalog
- [ ] message_monitoring model registered in Unity Catalog

### Serving Endpoints
- [ ] texter_simulator_llm_v2 endpoint created and running
  - Workspace: ctl-dev (dbc-e9387fef-8cf9)
- [ ] message_monitoring_llm endpoint created and running
  - Workspace: ctl-datascience (dbc-6dca8e8f-4084)

### Lambda Infrastructure (Terraform)
- [ ] Lambda function provisioned via Terraform
- [ ] IAM roles and policies configured
- [ ] SSM parameters created for endpoint URLs and bearer tokens
- [ ] Secrets Manager secret for router API key

### Lambda Configuration
- [ ] Lambda configured to route to texter_simulator_llm_v2 endpoint
- [ ] Lambda configured to route to message_monitoring_llm endpoint

### Lambda Code Deployment
- [ ] Lambda code deployed via GitHub Actions
- [ ] Smoke tests passing for both endpoints

### Dev Environment Details for App Team

**Lambda Function URL:**
- (To be filled in after verification)

**Router Endpoints (App should call):**
- `/api/v2/texter_simulator` - Texter Simulator endpoint
- `/api/v1/message_monitoring` - Message Monitoring endpoint
- `/api/v1/conversation_monitoring` - Conversation Monitoring endpoint

### Question: Go-Live Approval

Once end-to-end tests are completed in dev:
- Who needs to be informed before going live with models in production?
- Who needs to sign off on production deployment?
- Are there any App team or DS team validations required in dev before prod promotion?

---

## Prod Environment (ctl-prod)

### Model Registration
- [ ] texter_simulator model registered in Unity Catalog (ctl-prod workspace)
- [ ] message_monitoring model registered in Unity Catalog (ctl-prod workspace)

### Serving Endpoints
- [ ] texter_simulator_llm_v2 endpoint created and running
  - Workspace: ctl-prod (dbc-4c23fcf2-fac4)
  - Status: Exists (created by DS team)
- [ ] message_monitoring_llm endpoint created and running
  - Workspace: ctl-prod (dbc-4c23fcf2-fac4)
  - Status: To be created by Terraform (PR pending)

### Lambda Infrastructure (Terraform)
- [ ] Bootstrap applied (service principal, Secrets Manager credentials)
  - PR: DATA-1734/bootstrap-ctl-prod (pending review)
- [ ] Spacelift stack configured
  - PR: Merged (autodeploy disabled for production safety)
- [ ] Lambda function provisioned via Terraform
  - PR: DATA-1734/lambda-infrastructure (pending review)
- [ ] IAM roles and policies configured
- [ ] SSM parameters created for endpoint URLs and bearer tokens
- [ ] Secrets Manager secret for router API key

### Lambda Configuration
- [ ] Lambda configured to route to texter_simulator_llm_v2 endpoint
- [ ] Lambda configured to route to message_monitoring_llm endpoint

### Lambda Code Deployment
- [ ] GitHub Actions workflow for prod deployment
  - PR: DATA-1734/github-actions-workflow (pending review)
- [ ] Lambda code deployed (manual trigger with confirmation required)
- [ ] Smoke tests passing for both endpoints

### Prod Environment Details for App Team

**Lambda Function URL:**
- To be deployed

**Router Endpoints (App should call):**
- `/api/v2/texter_simulator` - Texter Simulator endpoint
- `/api/v1/message_monitoring` - Message Monitoring endpoint
- `/api/v1/conversation_monitoring` - Conversation Monitoring endpoint

---

## Open PRs for Production

1. **Bootstrap PR** - DATA-1734/bootstrap-ctl-prod
   - Creates service principal and credentials for Spacelift deployment
   - Requires manual tofu apply after merge

2. **Spacelift Autodeploy Fix** - DATA-1734/disable-spacelift-autodeploy-prod
   - Disables autodeploy for production safety
   - Deployments require manual trigger and approval

3. **Endpoint Creation PR** - DATA-1734/create-message-monitoring-endpoint
   - Creates message_monitoring_llm serving endpoint
   - Creates message_monitoring service principal

4. **Lambda Infrastructure PR** - DATA-1734/lambda-infrastructure
   - Creates Lambda function, IAM, SSM parameters
   - Configures routing to both serving endpoints

5. **GitHub Actions PR** - DATA-1734/github-actions-workflow
   - Adds production deployment workflow
   - Requires explicit DEPLOY TO PRODUCTION confirmation

---

## Deployment Order

1. Merge and apply Bootstrap PR (manual apply required)
2. Merge Endpoint Creation PR (Spacelift will run plan, manual confirm to apply)
3. Merge Lambda Infrastructure PR (Spacelift will run plan, manual confirm to apply)
4. Merge GitHub Actions PR
5. Trigger production deployment workflow with confirmation

---

## Action Items

- [ ] DS Team: Confirm models registered in ctl-prod Unity Catalog
- [ ] DS Team: Confirm texter_simulator_llm_v2 endpoint status in ctl-prod
- [ ] App Team: Confirm dev Lambda Function URL works for integration testing
- [ ] App Team: Define go-live approval process
- [ ] Data Eng: Apply bootstrap after PR merge
- [ ] Data Eng: Monitor Spacelift runs for infrastructure PRs
