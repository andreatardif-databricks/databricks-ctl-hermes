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
    branch origin/develop
    commit
    commit
    checkout main
    merge origin/develop tag:"v2.0.0 Production"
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
    branch origin/develop
    checkout origin/develop
    commit id:"Merge dev to feature" tag:"v1.0.0"
    branch feature/data-xxxx
    checkout feature/data-xxxx
    commit
    commit
    commit
    checkout origin/develop
    merge feature/data-xxxx id:"merge to dev" tag:"v2.0.0"
    checkout main
    merge origin/develop tag:"v2.0.0 Production"
```

### Hotfix Branch

On an emergency, you need to create a hotfix.  You will branch the hotfix branch off `main`, complete the changes, merge back to `main` and then merge the changes to `develop`.  Anyone with an open feature branch will need to merge the hotfix into their feature branches.


```mermaid
%%{init: { 'theme': 'base', 'gitGraph': { 'gitBranchLabel0': '#FF0000', 'gitBranchLabel1': '#00FF00', 'gitBranchLabel2': '#00FF00' } } }%%
gitGraph:
commit id:"Prod Commit" tag:"v1.0.0 Production"
branch hotfix-v1.0.1
checkout hotfix-v1.0.1
commit id:"Merge to Hotfix" tag:"v1.0.0 Hotfix"
commit id:"Hotfix-001"
commit id:"Hotfix-002"
commit id:"Hotfix-003"
checkout main
merge hotfix-v1.0.1 tag:"v1.0.1 Hotfix"
branch origin/develop
checkout origin/develop
merge hotfix-v1.0.1 tag:"v1.0.1 Hotfix"
```

### Release (Staging) Branch

We create a `release` branch as the staging area between `develop` and `main`.  The reason we create a release branch is an active buffer between active feature development on `develop` and production releases on `main`.  It allows you to:

* Finalize the release without disturbing feature development (decoupling)
* Perform final testing with production-like data in a production-like environment
* Make last minute changes/fixes before pushing to production.



```mermaid
%%{init: { 'theme': 'base', 'gitGraph': { 'gitBranchLabel0': '#FF0000', 'gitBranchLabel1': '#00FF00', 'gitBranchLabel2': '#00FF00' } } }%%
gitGraph:
commit id:"v1.0.0 Production"
branch origin/develop
checkout origin/develop
branch origin/release-v2.0.0
checkout origin/release-v2.0.0
commit id:"version number update"
commit id:"minor bug fixes"
commit id:"configuration for production"
checkout main
merge origin/release-v2.0.0 tag:"v2.0.0 Production"
checkout origin/develop
merge origin/release-v2.0.0 tag:"v2.0.0"
```

In practice, once ready for promotion, you cut a release branch off develop.

`git checkout develop`
`git checkout -b release/v1.2.0`

During testing on staging, you may make some minor changes and tweaks. These are committed to the release branch. This allows everyone to keep merging to develop and cutting feature branches while a release is on staging.

Merge to main when ready to deploy to production. GHA will do this.

 `git checkout main`
 `git merge release/v1.2.0`
 `git tag -a v1.2.0`

Merge your changes from the release branch back to develop. GHA will also do this.

`git checkout develop`
`git merge release/v1.2.0`

Delete the release branch.
