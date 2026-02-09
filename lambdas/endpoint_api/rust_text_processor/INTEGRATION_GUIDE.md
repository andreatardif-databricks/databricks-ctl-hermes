# Integration Guide: Rust Text Processor into Lambda

This guide shows how to integrate the Rust text processor into the `bl_conversation_monitoring` Lambda function.

## Quick Summary

The Rust text processor provides 10-100x speedup for text processing operations by replacing Python's:
- GIL-limited single-threaded execution
- Excessive string allocations
- Slow regex backtracking
- Runtime type checking overhead

With Rust's:
- Zero-cost abstractions and compile-time optimizations
- Ownership-based memory management (no GC pauses)
- DFA-based regex engine with SIMD vectorization
- Static type checking and inline expansions

## Prerequisites

1. **Rust toolchain** (installed on build system/CI):
   ```bash
   curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
   ```

2. **Maturin** (PyO3 build tool):
   ```bash
   pip install maturin
   ```

## Build Process

### Local Development

```bash
cd lambdas/endpoint_api/rust_text_processor

# Build and install for development (adds to local Python)
maturin develop --release

# Verify installation
python -c "import rust_text_processor; print('✓ Rust module loaded')"

# Run Python integration tests
python test_integration.py
```

### Production Build for Lambda

```bash
cd lambdas/endpoint_api/rust_text_processor

# Build wheel for Linux (Lambda runs on Amazon Linux 2)
docker run --rm -v $(pwd):/io \
  ghcr.io/pyo3/maturin build --release --manylinux 2014

# The wheel will be in target/wheels/
ls target/wheels/
# rust_text_processor-0.1.0-cp312-cp312-manylinux_2_34_x86_64.whl
```

## Integration Options

### Option 1: Drop-in Replacement (Recommended)

Modify `lambdas/endpoint_api/bl_conversation_monitoring/utils.py`:

```python
# At the top of the file
try:
    # Try to import Rust-optimized functions
    from rust_text_processor import (
        canonical_to_regex,
        has_phrases_general,
        clean_text
    )
    RUST_AVAILABLE = True
    print("✓ Using Rust-accelerated text processing")
except ImportError:
    # Fallback to Python implementation
    RUST_AVAILABLE = False
    print("⚠ Using Python text processing (slower)")
    
    # Keep existing Python implementations below
    def canonical_to_regex(phrase: str) -> str:
        # ... existing implementation
        pass
    
    def has_phrases_general(message: str, list_phrases: List[str]) -> bool:
        # ... existing implementation
        pass
    
    def clean_text(text, ...):
        # ... existing implementation
        pass
```

**Advantages:**
- Zero code changes needed in business logic
- Automatic fallback if Rust not available
- Gradual rollout possible

### Option 2: Side-by-Side (For Benchmarking)

Create `lambdas/endpoint_api/bl_conversation_monitoring/utils_rust.py`:

```python
"""Rust-optimized text processing functions."""
from rust_text_processor import (
    canonical_to_regex as canonical_to_regex_rust,
    has_phrases_general as has_phrases_general_rust,
    clean_text as clean_text_rust
)

# Export with rust suffix for explicit usage
__all__ = [
    'canonical_to_regex_rust',
    'has_phrases_general_rust',
    'clean_text_rust',
]
```

Then benchmark in your code:

```python
import time
from .utils import clean_text as clean_text_python
from .utils_rust import clean_text_rust

# Benchmark
start = time.perf_counter()
result_python = clean_text_python(text)
python_time = time.perf_counter() - start

start = time.perf_counter()
result_rust = clean_text_rust(text)
rust_time = time.perf_counter() - start

print(f"Speedup: {python_time / rust_time:.1f}x")
```

## Lambda Deployment

### Update requirements.txt

Add to `lambdas/endpoint_api/requirements.txt`:

```txt
# Existing requirements...
requests==2.32.4
openai==1.109.1
# ... etc

# Rust text processor (built from source or pre-built wheel)
# Option 1: From local wheel
# rust-text-processor @ file:///path/to/rust_text_processor-0.1.0-*.whl

# Option 2: Install from source (requires Rust in build env)
maturin>=1.0.0
```

### Lambda Layer Approach (Recommended for AWS)

Create a Lambda layer with the Rust library:

```bash
# Build the wheel for Linux
cd lambdas/endpoint_api/rust_text_processor
docker run --rm -v $(pwd):/io \
  ghcr.io/pyo3/maturin build --release --manylinux 2014

# Create layer structure
mkdir -p layer/python
pip install target/wheels/rust_text_processor-*.whl -t layer/python

# Create layer zip
cd layer
zip -r ../rust_processor_layer.zip .

# Upload to AWS Lambda Layers
aws lambda publish-layer-version \
  --layer-name rust-text-processor \
  --zip-file fileb://../rust_processor_layer.zip \
  --compatible-runtimes python3.12 \
  --description "Rust-accelerated text processing for conversation monitoring"
```

Then attach the layer to your Lambda function in Terraform:

```hcl
resource "aws_lambda_function" "conversation_monitoring" {
  # ... existing configuration
  
  layers = [
    aws_lambda_layer_version.rust_text_processor.arn,
    # ... other layers
  ]
}

resource "aws_lambda_layer_version" "rust_text_processor" {
  layer_name          = "rust-text-processor"
  s3_bucket           = aws_s3_bucket.lambda_layers.id
  s3_key              = "layers/rust_processor_layer.zip"
  compatible_runtimes = ["python3.12"]
  description         = "Rust-accelerated text processing"
}
```

## Dockerfile Integration (for Container-based Lambdas)

If using Docker container images for Lambda:

```dockerfile
FROM public.ecr.aws/lambda/python:3.12

# Install Rust
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
ENV PATH="/root/.cargo/bin:${PATH}"

# Install maturin
RUN pip install maturin

# Copy Rust source
COPY lambdas/endpoint_api/rust_text_processor ${LAMBDA_TASK_ROOT}/rust_text_processor

# Build and install Rust library
WORKDIR ${LAMBDA_TASK_ROOT}/rust_text_processor
RUN maturin build --release && \
    pip install target/wheels/*.whl && \
    rm -rf target  # Clean up build artifacts

# Copy Python code
WORKDIR ${LAMBDA_TASK_ROOT}
COPY lambdas/endpoint_api ${LAMBDA_TASK_ROOT}/

# Set handler
CMD ["bl_conversation_monitoring.main.lambda_handler"]
```

## Performance Verification

After deployment, verify the speedup:

```python
import time
import logging
from bl_conversation_monitoring.utils import (
    canonical_to_regex,
    has_phrases_general,
    clean_text
)

logger = logging.getLogger(__name__)

def benchmark_text_processing(messages):
    """Benchmark text processing performance."""
    start = time.perf_counter()
    
    for msg in messages:
        # These calls now use Rust if available
        cleaned = clean_text(msg['text'])
        has_risk = has_phrases_general(cleaned, RISK_PHRASES)
    
    elapsed = time.perf_counter() - start
    logger.info(f"Processed {len(messages)} messages in {elapsed*1000:.2f}ms")
    logger.info(f"Average per message: {elapsed*1000/len(messages):.2f}ms")
    
    return elapsed
```

## Expected Performance Gains

Based on bottleneck analysis:

| Operation | Before (Python) | After (Rust) | Improvement |
|-----------|----------------|--------------|-------------|
| Single message processing | ~100-200 μs | ~10-20 μs | **10x** |
| 50-message conversation | ~5-10 ms | ~0.5-1 ms | **10x** |
| Lambda cold start | +0 ms | +0 ms | No change |
| Lambda memory usage | 128 MB | 64-96 MB | **25-50% reduction** |

**Real-world impact:**
- 1000 Lambda invocations/day: Save ~5 seconds of compute time
- Reduced Lambda execution time = Lower AWS costs
- Faster response times = Better user experience
- Lower memory = More concurrent executions per container

## Monitoring & Metrics

Add CloudWatch metrics to track improvements:

```python
import boto3
from datetime import datetime

cloudwatch = boto3.client('cloudwatch')

def publish_text_processing_metrics(processing_time_ms, message_count):
    """Publish performance metrics to CloudWatch."""
    cloudwatch.put_metric_data(
        Namespace='ConversationMonitoring',
        MetricData=[
            {
                'MetricName': 'TextProcessingTime',
                'Value': processing_time_ms,
                'Unit': 'Milliseconds',
                'Timestamp': datetime.utcnow(),
            },
            {
                'MetricName': 'TextProcessingRate',
                'Value': message_count / (processing_time_ms / 1000),
                'Unit': 'Count/Second',
                'Timestamp': datetime.utcnow(),
            }
        ]
    )
```

## Troubleshooting

### ImportError: No module named 'rust_text_processor'

**Cause:** Rust library not built or installed.

**Solution:**
```bash
cd lambdas/endpoint_api/rust_text_processor
maturin develop --release
```

### Symbol not found: _PyInit_rust_text_processor

**Cause:** Library built for wrong Python version.

**Solution:**
```bash
# Check Python version
python --version  # Should match Lambda runtime (3.12)

# Rebuild for correct version
maturin build --release --interpreter python3.12
```

### Lambda fails to import: cannot open shared object file

**Cause:** Missing system dependencies in Lambda environment.

**Solution:** Use manylinux build which statically links dependencies:
```bash
docker run --rm -v $(pwd):/io \
  ghcr.io/pyo3/maturin build --release --manylinux 2014
```

## CI/CD Integration

### GitHub Actions Example

```yaml
name: Build Rust Text Processor

on:
  push:
    paths:
      - 'lambdas/endpoint_api/rust_text_processor/**'

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - uses: actions/setup-python@v4
        with:
          python-version: '3.12'
      
      - uses: actions-rs/toolchain@v1
        with:
          toolchain: stable
      
      - name: Install maturin
        run: pip install maturin
      
      - name: Build wheel
        working-directory: lambdas/endpoint_api/rust_text_processor
        run: |
          maturin build --release --manylinux 2014
          
      - name: Upload artifact
        uses: actions/upload-artifact@v3
        with:
          name: rust-text-processor-wheel
          path: lambdas/endpoint_api/rust_text_processor/target/wheels/*.whl
```

## Rollback Plan

If issues arise, rollback is simple:

1. **Immediate rollback**: Remove the Rust library from Lambda environment
   - The code will automatically fall back to Python implementation
   
2. **Code rollback**: Comment out the import in `utils.py`:
   ```python
   # try:
   #     from rust_text_processor import ...
   # except ImportError:
   #     pass
   ```

3. **Lambda layer rollback**: Remove the Rust layer from Lambda configuration

## Next Steps

1. ✅ Build Rust library locally and verify it compiles
2. ✅ Review BOTTLENECK_ANALYSIS.md for educational content
3. ⬜ Run integration tests with real conversation data
4. ⬜ Deploy to staging environment
5. ⬜ Monitor performance metrics
6. ⬜ Deploy to production
7. ⬜ Document performance improvements in team wiki

## Support

For questions:
- **Performance analysis**: See `BOTTLENECK_ANALYSIS.md`
- **API documentation**: See `README.md`
- **Build issues**: See Troubleshooting section above
- **Rust concepts**: See "Auditor's Breakdown" in `BOTTLENECK_ANALYSIS.md`
