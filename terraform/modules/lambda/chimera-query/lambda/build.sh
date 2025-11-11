#!/bin/bash
# Build script for Lambda deployment package with psycopg2 dependency
#
# This script creates a deployment package that includes psycopg2-binary
# which is required for PostgreSQL connections.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="${SCRIPT_DIR}/build"
PACKAGE_DIR="${SCRIPT_DIR}/package"

echo "=== Building Lambda deployment package ==="

# Clean previous builds
echo "Cleaning previous builds..."
rm -rf "$BUILD_DIR" "$PACKAGE_DIR"
mkdir -p "$BUILD_DIR" "$PACKAGE_DIR"

# Install dependencies
echo "Installing Python dependencies..."
pip install -r "${SCRIPT_DIR}/requirements.txt" -t "$PACKAGE_DIR" --platform manylinux2014_x86_64 --only-binary=:all:

# Copy Lambda function code
echo "Copying Lambda function code..."
cp "${SCRIPT_DIR}/chimera_query.py" "$PACKAGE_DIR/"

# Create zip file
echo "Creating deployment package..."
cd "$PACKAGE_DIR"
zip -r "${BUILD_DIR}/lambda_function.zip" . -q

echo "✓ Deployment package created: ${BUILD_DIR}/lambda_function.zip"
echo "✓ Package size: $(du -h ${BUILD_DIR}/lambda_function.zip | cut -f1)"

# Cleanup
cd "$SCRIPT_DIR"
rm -rf "$PACKAGE_DIR"

echo "=== Build complete ==="
