# Chimera CDC Reader Lambda Function

This Lambda function reads Change Data Capture (CDC) events from the Chimera database.

## Local Development

### Build and Test Locally

```bash
# Build the Docker image
docker build -t chimera-cdc-reader:latest .

# Run locally
docker run -p 9000:8080 chimera-cdc-reader:latest

# Test the function (in another terminal)
curl -XPOST "http://localhost:9000/2015-03-31/functions/function/invocations" \
  -d '{"test": "event"}'
```

## Deployment

The Lambda function is deployed via Terraform and uses a Docker container image stored in ECR.

### Manual Build and Push

```bash
# Authenticate Docker to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 851725615284.dkr.ecr.us-east-1.amazonaws.com

# Build the image
docker build -t chimera-cdc-reader:latest .

# Tag the image
docker tag chimera-cdc-reader:latest 851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader:latest

# Push to ECR
docker push 851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader:latest
```

### Automated Deployment

GitHub Actions automatically builds and pushes the Docker image to ECR on every push to main.

## Environment Variables

- `ENVIRONMENT`: Environment name (data-sandbox, production, etc.)
- `LOG_LEVEL`: Logging level (INFO, DEBUG, WARNING, ERROR)

## Function Details

- **Runtime**: Python 3.12 (Container)
- **Memory**: 512 MB (configurable)
- **Timeout**: 5 minutes (configurable)
- **Architecture**: x86_64
