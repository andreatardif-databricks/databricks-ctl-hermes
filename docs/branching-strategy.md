# Hermes Branching Strategy

Hermes implements a basic gitflow branching strategy to manage development, staging, and production deployments into environments. It's a branching strategy that supports collaboration and scalable environments.

Why?

* Reduces time by automating merges and maximizing code-writing time
* Easy and sustainable workflow control
* Good way to track the project with a tagging strategy with easy checkpoints
* Supports hotfix processes
* Clear distinction between develop, staging, and main for feature development.
* Supports deployment of individual feature branches.


## High-Level System for Data Engineering

Data-engineering and any other data-related teams will be using standard gitflow for their promotion system.  Due to both the nature of DABs and Terraform, this is the cleanest promotion strategy available.

1. We will work on feature branches for development.
2. An origin/develop branch will be the "source of truth" for the deployment.
3. When we're ready, we will cut a release branch from develop and deploy it to staging.
4. And after the gate, we will deploy to production.


![Branching Strategy](./branching_strategy.png "Basic Branching and Build Stratgy")

## Basic Gitflow

Gitflow has 5 major workflows for branching and merging:

1. The standard origin/main, that is always the source of truth for production.  It can be redeployed anywhere at any time to reproduce main.
2. The develop branch which branches from main and allows development releases/
3. The feature branch flow which allows engineers to work locally on feature branches.
4. The hotfix branch flow which allows for break glass emergies.
5. The release branch flow which allows for staging/pre-prod and integration environments that are "production-like."

### Main Branch

This is `origin/main`.  It's purpose is to hold production-ready code that can be deployed at any time into any environment.  

```mermaid
%%{init: { 'theme': 'base', 'gitGraph': { 'gitBranchLabel0': '#FF0000', 'gitBranchLabel1': '#00FF00', 'gitBranchLabel2': '#0000FF' } } }%%
gitGraph:
    commit id:"Alpha" tag:"v1.0.0"
    commit id:"Beta" tag:"v2.0.0"
    commit id:"Gamma" tag:"v3.0.0"
```

### Develop Branch
The develop branch holds *pre-production* that is deployed to a development environment.  It is the source of truth for development environments.  It branches from `main`.

```mermaid
%%{init: { 'theme': 'base', 'gitGraph': { 'gitBranchLabel0': '#FF0000', 'gitBranchLabel1': '#00FF00', 'gitBranchLabel2': '#0000FF' } } }%%
gitGraph:
    commit id:"Alpha" tag:"v1.0.0 Production" 
    branch develop
    commit
    commit
    checkout main
    merge develop tag:"v2.0.0 Production"
```

### Feature Branch

Feature branches are where engineering work happens.  Branch should be named `feature\data-xxxx` to match the ticket in JIRA.  JIRA will automatically pick up the feature branch, changes, tags, and merges.  

1. Branch off develop to create a feature branch
2. Develop on the feature branch and deploy `bundle deploy` to dev.
3. After a code review PR Merge -> Develop.
4. Deploy develop to dev into source-of-truth dev.
5. Merge develop -> main if not using release branches.

```mermaid
%%{init: { 'theme': 'base', 'gitGraph': { 'gitBranchLabel0': '#FF0000', 'gitBranchLabel1': '#00FF00', 'gitBranchLabel2': '#0000FF' } } }%%
gitGraph:
    commit id:"Prod Commit" tag:"v1.0.0 Production"
    branch develop
    checkout develop
    commit id:"Merge dev to feature" tag:"v1.0.0"
    branch feature/data-xxxx
    checkout feature/data-xxxx
    commit
    commit
    commit
    checkout develop
    merge feature/data-xxxx id:"merge to dev" tag:"v2.0.0"
    checkout main
    merge develop tag:"v2.0.0 Production"
```

### Hotfix Branch

On an emergency, you need to create a hotfix.  You will branch the hotfix branch off `main`, complete the changes, merge back to `main` and then merge the changes to `develop`.  Anyone with an open feature branch will need to merge the hotfix into their feature branches.


```mermaid
%%{init: { 'theme': 'base', 'gitGraph': { 'gitBranchLabel0': '#FF0000', 'gitBranchLabel1': '#00FF00', 'gitBranchLabel2': '#00FF00' } } }%%
gitGraph:
commit id:"Prod Commit" tag:"v1.0.0 Production"
branch hotfix
checkout hotfix
commit id:"Merge to Hotfix" tag:"v1.0.0 Hotfix"
commit id:"Hotfix-001"
commit id:"Hotfix-002"
commit id:"Hotfix-003"
checkout main
merge hotfix tag:"v1.0.1 Hotfix"
branch develop
checkout develop
merge hotfix tag:"v1.0.1 Hotfix"
```

### Release (Staging) Branch

When it is time to release, you merge down to the release branch.  That's where you perform smoke tests, end-to-end testing, and fix production-specific code.  When it is time to release, merge back into main and develop.  We deploy from `main`.

```mermaid
%%{init: { 'theme': 'base', 'gitGraph': { 'gitBranchLabel0': '#FF0000', 'gitBranchLabel1': '#00FF00', 'gitBranchLabel2': '#00FF00' } } }%%
gitGraph:
commit id:"v1.0.0 Production"
branch develop
checkout develop
commit id:"merge to release"
branch release/staging
commit id:"v1.0.0 Release"
checkout release/staging
merge develop tag:"start-of-v1.1.0 Release"
commit id:"specific features"
commit id:"more features"
commit id:"v1.1.0 Release"
checkout main
merge release/staging id:"merge to prod" tag:"v1.1.0 Production"
checkout develop
merge release/staging id:"merge to dev" tag:"v1.1.0"
```


