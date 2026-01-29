# CDC Vendor Evaluation: Key Questions & Testing Rubric

## Security & Networking

- **Encryption in transit** → “Can you confirm which protocols and ciphers are used for encrypting data in transit?”
- **Encryption at rest** → “How is data encrypted at rest across public vs private deployments, and who manages the keys?”
- **Secrets management** → “How are connection credentials stored and rotated and can we manage secrets through our own KMS?”
- **IAM role integration** → “Can connectors assume our AWS IAM roles directly, or must we provide static keys?”
- **Private networking** → “Does the product support VPC peering or PrivateLink for sources/destinations, and are there additional costs?”
- **Data staged in vendor cloud** → “During capture or processing, does the vendor ever stage our data in its cloud and, if so, for how long?”

## Programmatic Build

- **Pipelines definable via API** → “Is the full data orchestration tool catalog exposed via API/CLI so we can create and update pipelines programmatically?”
- **Terraform provider available** → “Is there a Terraform provider or plans for it, or is API/CLI the only programmatic option?”
- **Config export/import** → “Can we export pipeline definitions and import into another environment or into version control?”
- **Environment promotion** → “What's the recommended workflow for promoting a pipeline from dev → stage → prod?”
- **CI/CD validation/drift detection** → “Are there built-in APIs/tools to validate pipeline definitions in CI/CD and detect drift from deployed state?”

## Reliability & Delivery

- **At-least-once delivery** → “What guarantees do you provide on at-least-once delivery, and under what failure scenarios does this apply?”
- **Exactly-once delivery** → “Describe how exactly-once semantics are implemented. Are there fallback scenarios to at-least-once?”
- **Ordering guarantees** → “How is message ordering preserved or reconstructed when consuming from sources like PostgreSQL or Kafka?”

---

_These were used for deep-dive vendor/solution validation interviews and written responses._
