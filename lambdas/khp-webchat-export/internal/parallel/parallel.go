// Package parallel provides utilities for parallel processing using goroutines.
package parallel

import "sync"

// ForEach executes fn on each element of slice in parallel.
// The function receives the index and can modify the slice in place.
func ForEach[T any](slice []T, fn func(i int, item *T)) {
	var wg sync.WaitGroup
	for i := range slice {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			fn(idx, &slice[idx])
		}(i)
	}
	wg.Wait()
}
