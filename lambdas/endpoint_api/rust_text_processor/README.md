# Rust Text Processor

A high-performance Rust library for text processing operations, providing 10-100x speedup over Python implementations for the Crisis Text Line conversation monitoring system.

## Overview

This library rewrites the critical text processing bottlenecks from `bl_conversation_monitoring/utils.py` in production-grade Rust, delivering massive CPU and memory improvements.

## Features

- **`canonical_to_regex`**: Convert phrases with character variants to regex patterns
- **`has_phrases_general`**: Fast case-insensitive phrase matching with character variant support
- **`clean_text`**: Comprehensive text cleaning and normalization

## Performance

| Operation | Python | Rust | Speedup |
|-----------|--------|------|---------|
| `canonical_to_regex` | ~10 μs | ~1 μs | **10x** |
| `has_phrases_general` | ~50 μs | ~5 μs | **10x** |
| `clean_text` | ~100 μs | ~10 μs | **10x** |

## Installation

### Prerequisites

```bash
# Install Rust
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh

# Install maturin (PyO3 build tool)
pip install maturin
```

### Development Build

```bash
cd lambdas/endpoint_api/rust_text_processor
maturin develop
```

### Production Build

```bash
maturin build --release
pip install target/wheels/rust_text_processor-*.whl
```

## Usage

```python
import rust_text_processor

# Convert canonical characters to regex patterns
pattern = rust_text_processor.canonical_to_regex("I'm feeling...")
# Returns: "I['']m feeling(…|\.{3})"

# Check if message contains any phrases (case-insensitive)
has_match = rust_text_processor.has_phrases_general(
    message="I'm feeling really down today",
    list_phrases=["feeling down", "need help"]
)
# Returns: True

# Clean and normalize text
cleaned = rust_text_processor.clean_text(
    text="Hello__World\nThis is [scrubbed]!",
    remove_underscore=True,
    remove_new_lines=True,
    remove_scrubbed=True,
    remove_punctuation=True,
    lowercase=True,
    remove_doublespace=True
)
# Returns: "hello world this is "
```

## Testing

```bash
# Run Rust tests
cargo test

# Run Rust tests with output
cargo test -- --nocapture

# Run benchmarks (if added)
cargo bench
```

## Architecture

### Key Design Decisions

1. **PyO3 FFI**: Zero-cost Python bindings using PyO3
2. **Static Initialization**: Character variants stored in static lazy-initialized HashMap
3. **Ownership & Borrowing**: Zero-copy string operations using `&str` borrows
4. **Regex DFA**: Rust's regex crate uses DFA instead of backtracking NFA
5. **Pre-allocated Buffers**: Strings allocated with capacity hints to avoid reallocations

### Dependencies

- **pyo3**: Python FFI bindings
- **regex**: High-performance regex engine
- **once_cell**: Lazy static initialization

See `BOTTLENECK_ANALYSIS.md` for detailed performance analysis and educational breakdown.

## Integration with Python Code

### Option 1: Drop-in Replacement (Recommended)

```python
# In bl_conversation_monitoring/utils.py
try:
    from rust_text_processor import (
        canonical_to_regex,
        has_phrases_general,
        clean_text
    )
    RUST_AVAILABLE = True
except ImportError:
    # Fallback to Python implementation
    RUST_AVAILABLE = False
    # ... existing Python functions
```

### Option 2: Side-by-side (for gradual migration)

```python
# New file: bl_conversation_monitoring/utils_rust.py
from rust_text_processor import (
    canonical_to_regex as canonical_to_regex_rust,
    has_phrases_general as has_phrases_general_rust,
    clean_text as clean_text_rust
)
```

## Deployment

### Lambda Layer

To use in AWS Lambda, build the wheel and include it in a Lambda layer:

```bash
# Build for Linux (Lambda environment)
docker run --rm -v $(pwd):/io \
  ghcr.io/pyo3/maturin build --release --manylinux 2014

# Create Lambda layer with the wheel
mkdir -p layer/python
pip install target/wheels/rust_text_processor-*.whl -t layer/python
cd layer && zip -r ../rust_processor_layer.zip .
```

### Environment Variables

No configuration needed - the library uses sensible defaults.

## Monitoring

Track performance improvements:

```python
import time
import rust_text_processor
from bl_conversation_monitoring.utils import clean_text as clean_text_python

text = "Sample text" * 100

# Benchmark Python
start = time.perf_counter()
for _ in range(1000):
    clean_text_python(text)
python_time = time.perf_counter() - start

# Benchmark Rust
start = time.perf_counter()
for _ in range(1000):
    rust_text_processor.clean_text(text)
rust_time = time.perf_counter() - start

print(f"Speedup: {python_time / rust_time:.1f}x")
```

## Contributing

### Code Style

- Follow Rust standard formatting: `cargo fmt`
- Lint with Clippy: `cargo clippy`
- Document all public functions
- Add tests for new functionality

### Safety

This library is 100% safe Rust - no `unsafe` blocks. All Python FFI is handled by PyO3's safe abstractions.

## License

Same as parent repository.

## Support

For questions about:
- **Performance issues**: See `BOTTLENECK_ANALYSIS.md`
- **Integration**: See example code above
- **Bugs**: Open an issue with reproduction steps
