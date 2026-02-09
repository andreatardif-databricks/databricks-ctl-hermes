#!/bin/bash
# Build script for Rust text processor

set -e

echo "================================"
echo "Rust Text Processor Build Script"
echo "================================"
echo ""

# Check if Rust is installed
if ! command -v cargo &> /dev/null; then
    echo "Error: Rust is not installed"
    echo "Install from: https://rustup.rs/"
    exit 1
fi

echo "✓ Rust installed: $(cargo --version)"

# Check if maturin is installed
if ! command -v maturin &> /dev/null; then
    echo "⚠ maturin not found, installing..."
    pip install maturin
fi

echo "✓ maturin installed: $(maturin --version)"
echo ""

# Run Rust tests
echo "Running Rust unit tests..."
echo "-------------------------"
cargo test --color=always
echo ""

# Build for development
echo "Building Python extension (development)..."
echo "----------------------------------------"
maturin develop --release
echo ""

# Run integration tests
echo "Running Python integration tests..."
echo "-----------------------------------"
python test_integration.py
echo ""

echo "================================"
echo "✓ Build completed successfully!"
echo "================================"
echo ""
echo "The Rust module is now available in Python:"
echo "  import rust_text_processor"
echo ""
