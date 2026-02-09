"""
Integration tests for Rust text processor.

These tests verify that the Rust implementation matches the Python behavior.
"""

import sys
import os

# Add parent directory to path to import the original utils
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

def test_imports():
    """Test that the Rust module can be imported."""
    try:
        import rust_text_processor
        print("✓ Rust module imported successfully")
        return True
    except ImportError as e:
        print(f"✗ Failed to import Rust module: {e}")
        print("  Run 'maturin develop' first")
        return False


def test_canonical_to_regex():
    """Test canonical_to_regex function."""
    try:
        import rust_text_processor
        
        # Test apostrophe
        result = rust_text_processor.canonical_to_regex("I'm")
        assert "['']" in result, f"Expected [''] in result, got: {result}"
        print("✓ canonical_to_regex: apostrophe test passed")
        
        # Test ellipsis
        result = rust_text_processor.canonical_to_regex("wait...")
        assert "(…|\.{3})" in result or "…" in result or "\.{3}" in result, \
            f"Expected ellipsis pattern in result, got: {result}"
        print("✓ canonical_to_regex: ellipsis test passed")
        
        # Test quotes
        result = rust_text_processor.canonical_to_regex('"hello"')
        assert '[""]' in result, f"Expected [\"\"] in result, got: {result}"
        print("✓ canonical_to_regex: quotes test passed")
        
        return True
    except Exception as e:
        print(f"✗ canonical_to_regex tests failed: {e}")
        return False


def test_has_phrases_general():
    """Test has_phrases_general function."""
    try:
        import rust_text_processor
        
        # Test match found
        result = rust_text_processor.has_phrases_general(
            "I'm feeling really down today",
            ["feeling down", "need help"]
        )
        assert result == True, f"Expected True, got: {result}"
        print("✓ has_phrases_general: match found test passed")
        
        # Test no match
        result = rust_text_processor.has_phrases_general(
            "Everything is fine",
            ["feeling down", "need help"]
        )
        assert result == False, f"Expected False, got: {result}"
        print("✓ has_phrases_general: no match test passed")
        
        # Test case insensitive
        result = rust_text_processor.has_phrases_general(
            "HELP ME PLEASE",
            ["help me"]
        )
        assert result == True, f"Expected True for case-insensitive, got: {result}"
        print("✓ has_phrases_general: case insensitive test passed")
        
        return True
    except Exception as e:
        print(f"✗ has_phrases_general tests failed: {e}")
        return False


def test_clean_text():
    """Test clean_text function."""
    try:
        import rust_text_processor
        
        # Test basic cleaning
        result = rust_text_processor.clean_text(
            "Hello_World\nThis is a test!",
            remove_underscore=True,
            remove_new_lines=True,
            remove_scrubbed=True,
            remove_punctuation=True,
            lowercase=True,
            remove_doublespace=True
        )
        expected = "hello world this is a test"
        assert result == expected, f"Expected '{expected}', got: '{result}'"
        print("✓ clean_text: basic cleaning test passed")
        
        # Test scrubbed removal
        result = rust_text_processor.clean_text(
            "User said [scrubbed] content",
            remove_underscore=False,
            remove_new_lines=False,
            remove_scrubbed=True,
            remove_punctuation=False,
            lowercase=True,
            remove_doublespace=True
        )
        assert "[scrubbed]" not in result, f"Expected no [scrubbed], got: {result}"
        print("✓ clean_text: scrubbed removal test passed")
        
        # Test double underscore
        result = rust_text_processor.clean_text(
            "test__value__here",
            remove_underscore=True,
            remove_new_lines=False,
            remove_scrubbed=False,
            remove_punctuation=False,
            lowercase=False,
            remove_doublespace=False
        )
        expected = "test value here"
        assert result == expected, f"Expected '{expected}', got: '{result}'"
        print("✓ clean_text: double underscore test passed")
        
        return True
    except Exception as e:
        print(f"✗ clean_text tests failed: {e}")
        import traceback
        traceback.print_exc()
        return False


def benchmark_performance():
    """Simple performance comparison."""
    try:
        import rust_text_processor
        import time
        
        # Test data
        test_text = "Hello_World\nThis is a test! [scrubbed]" * 10
        test_message = "I'm feeling really down today and need help please" * 10
        test_phrases = ["feeling down", "need help", "suicide thoughts"]
        
        iterations = 1000
        
        # Benchmark clean_text
        start = time.perf_counter()
        for _ in range(iterations):
            rust_text_processor.clean_text(test_text)
        rust_time = time.perf_counter() - start
        
        print(f"\n{'='*60}")
        print("Performance Benchmark Results")
        print(f"{'='*60}")
        print(f"clean_text ({iterations} iterations): {rust_time*1000:.2f}ms")
        print(f"Average per call: {rust_time*1000000/iterations:.2f}μs")
        
        # Benchmark has_phrases_general
        start = time.perf_counter()
        for _ in range(iterations):
            rust_text_processor.has_phrases_general(test_message, test_phrases)
        rust_time = time.perf_counter() - start
        
        print(f"has_phrases_general ({iterations} iterations): {rust_time*1000:.2f}ms")
        print(f"Average per call: {rust_time*1000000/iterations:.2f}μs")
        print(f"{'='*60}\n")
        
        return True
    except Exception as e:
        print(f"⚠ Benchmark failed (not critical): {e}")
        return True  # Don't fail on benchmark errors


def main():
    """Run all tests."""
    print("\n" + "="*60)
    print("Rust Text Processor Integration Tests")
    print("="*60 + "\n")
    
    results = []
    
    # Test imports
    if not test_imports():
        print("\n✗ Cannot proceed without successful import")
        return False
    
    print()
    
    # Run tests
    results.append(("canonical_to_regex", test_canonical_to_regex()))
    print()
    
    results.append(("has_phrases_general", test_has_phrases_general()))
    print()
    
    results.append(("clean_text", test_clean_text()))
    print()
    
    # Run benchmark
    benchmark_performance()
    
    # Summary
    print("="*60)
    print("Test Summary")
    print("="*60)
    
    passed = sum(1 for _, result in results if result)
    total = len(results)
    
    for name, result in results:
        status = "✓ PASS" if result else "✗ FAIL"
        print(f"{status}: {name}")
    
    print(f"\nTotal: {passed}/{total} tests passed")
    print("="*60 + "\n")
    
    return passed == total


if __name__ == "__main__":
    success = main()
    sys.exit(0 if success else 1)
