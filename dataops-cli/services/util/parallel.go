package util

import (
	"sync"
)

// ParallelExecutor executes functions concurrently and collects results
type ParallelExecutor[T any] struct {
	maxConcurrency int
}

// NewParallelExecutor creates a new parallel executor
// maxConcurrency: maximum number of concurrent goroutines (0 = unlimited)
func NewParallelExecutor[T any](maxConcurrency int) *ParallelExecutor[T] {
	return &ParallelExecutor[T]{
		maxConcurrency: maxConcurrency,
	}
}

// Execute runs the given function for each item in parallel and returns all results
// items: slice of input items to process
// fn: function to execute for each item
// Returns: slice of results in the same order as input items
func (pe *ParallelExecutor[T]) Execute(items []interface{}, fn func(interface{}) T) []T {
	if len(items) == 0 {
		return nil
	}

	results := make([]T, len(items))
	var wg sync.WaitGroup

	// Use semaphore pattern if max concurrency is set
	var sem chan struct{}
	if pe.maxConcurrency > 0 {
		sem = make(chan struct{}, pe.maxConcurrency)
	}

	for i, item := range items {
		wg.Add(1)

		go func(index int, input interface{}) {
			defer wg.Done()

			// Acquire semaphore if using concurrency limit
			if sem != nil {
				sem <- struct{}{}
				defer func() { <-sem }()
			}

			results[index] = fn(input)
		}(i, item)
	}

	wg.Wait()
	return results
}

// ExecuteWithErrors runs functions in parallel and collects both results and errors
// Returns: slice of results and slice of errors (nil if no error for that item)
func (pe *ParallelExecutor[T]) ExecuteWithErrors(items []interface{}, fn func(interface{}) (T, error)) ([]T, []error) {
	if len(items) == 0 {
		return nil, nil
	}

	results := make([]T, len(items))
	errors := make([]error, len(items))
	var wg sync.WaitGroup

	var sem chan struct{}
	if pe.maxConcurrency > 0 {
		sem = make(chan struct{}, pe.maxConcurrency)
	}

	for i, item := range items {
		wg.Add(1)

		go func(index int, input interface{}) {
			defer wg.Done()

			if sem != nil {
				sem <- struct{}{}
				defer func() { <-sem }()
			}

			result, err := fn(input)
			results[index] = result
			errors[index] = err
		}(i, item)
	}

	wg.Wait()
	return results, errors
}

// Map is a convenience function for parallel map operations
// Transforms each item using the provided function
func Map[T any, R any](items []T, fn func(T) R) []R {
	if len(items) == 0 {
		return nil
	}

	results := make([]R, len(items))
	var wg sync.WaitGroup

	for i, item := range items {
		wg.Add(1)

		go func(index int, input T) {
			defer wg.Done()
			results[index] = fn(input)
		}(i, item)
	}

	wg.Wait()
	return results
}

// Filter is a convenience function for parallel filter operations
// Returns items where the predicate function returns true
func Filter[T any](items []T, predicate func(T) bool) []T {
	if len(items) == 0 {
		return nil
	}

	type result struct {
		index int
		value T
		keep  bool
	}

	resultsChan := make(chan result, len(items))
	var wg sync.WaitGroup

	for i, item := range items {
		wg.Add(1)

		go func(index int, input T) {
			defer wg.Done()
			keep := predicate(input)
			resultsChan <- result{index: index, value: input, keep: keep}
		}(i, item)
	}

	go func() {
		wg.Wait()
		close(resultsChan)
	}()

	var filtered []T
	for r := range resultsChan {
		if r.keep {
			filtered = append(filtered, r.value)
		}
	}

	return filtered
}

// ForEach executes a function for each item in parallel (no return value)
// Useful for side effects like logging or updating external state
func ForEach[T any](items []T, fn func(T)) {
	if len(items) == 0 {
		return
	}

	var wg sync.WaitGroup

	for _, item := range items {
		wg.Add(1)

		go func(input T) {
			defer wg.Done()
			fn(input)
		}(item)
	}

	wg.Wait()
}
