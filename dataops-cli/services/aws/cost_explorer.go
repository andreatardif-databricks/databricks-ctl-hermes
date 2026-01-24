package aws

import (
	"context"
	"fmt"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/costexplorer"
	"github.com/aws/aws-sdk-go-v2/service/costexplorer/types"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// LoadAWSConfig loads AWS configuration for the specified profile
func LoadAWSConfig(profileName string) (aws.Config, error) {
	ctx := context.Background()
	cfg, err := config.LoadDefaultConfig(ctx,
		config.WithSharedConfigProfile(profileName),
	)
	if err != nil {
		return aws.Config{}, util.AWSError(
			fmt.Sprintf("failed to load AWS config for profile '%s'", profileName),
			err,
		)
	}
	return cfg, nil
}

// GetClusterCost fetches the total EC2 cost for a Databricks cluster using AWS Cost Explorer
func GetClusterCost(ctx context.Context, cfg aws.Config, clusterID string, startTime, endTime time.Time) (float64, error) {
	client := costexplorer.NewFromConfig(cfg)

	// Format dates as YYYY-MM-DD
	startDate := startTime.Format("2006-01-02")
	endDate := endTime.Format("2006-01-02")

	// Ensure end date is not in the future
	now := time.Now().UTC()
	if endTime.After(now) {
		endDate = now.Format("2006-01-02")
	}

	util.Debug("Fetching cost for cluster %s from %s to %s", clusterID, startDate, endDate)

	// Build the cost query
	input := &costexplorer.GetCostAndUsageInput{
		TimePeriod: &types.DateInterval{
			Start: aws.String(startDate),
			End:   aws.String(endDate),
		},
		Granularity: types.GranularityMonthly,
		Metrics:     []string{"UnblendedCost"},
		Filter: &types.Expression{
			And: []types.Expression{
				{
					Tags: &types.TagValues{
						Key:    aws.String("ClusterId"),
						Values: []string{clusterID},
					},
				},
				{
					Dimensions: &types.DimensionValues{
						Key:    types.DimensionService,
						Values: []string{"Amazon Elastic Compute Cloud - Compute"},
					},
				},
			},
		},
	}

	result, err := client.GetCostAndUsage(ctx, input)
	if err != nil {
		return 0, util.AWSError("failed to get cost data", err)
	}

	// Sum up the costs across all time periods
	var totalCost float64
	for _, resultByTime := range result.ResultsByTime {
		if resultByTime.Total != nil {
			if cost, ok := resultByTime.Total["UnblendedCost"]; ok {
				if cost.Amount != nil {
					var amount float64
					fmt.Sscanf(*cost.Amount, "%f", &amount)
					totalCost += amount
				}
			}
		}
	}

	util.Debug("Total cost for cluster %s: $%.2f", clusterID, totalCost)
	return totalCost, nil
}

// GetClustersCosts fetches costs for multiple clusters concurrently
func GetClustersCosts(ctx context.Context, cfg aws.Config, clusters []map[string]interface{}) map[string]float64 {
	costs := make(map[string]float64)
	costChan := make(chan struct {
		clusterID string
		cost      float64
	}, len(clusters))

	// Launch goroutines to fetch costs concurrently
	for _, cluster := range clusters {
		go func(c map[string]interface{}) {
			clusterID, _ := c["cluster_id"].(string)

			// Parse start and end times
			var startTime, endTime time.Time

			// Try to get start_time from cluster data
			if st, ok := c["start_time"].(float64); ok {
				startTime = time.Unix(int64(st/1000), 0).UTC()
			} else {
				// Default to 30 days ago if no start time
				startTime = time.Now().UTC().AddDate(0, 0, -30)
			}

			// Try to get terminated_time from cluster data
			if tt, ok := c["terminated_time"].(float64); ok {
				endTime = time.Unix(int64(tt/1000), 0).UTC()
			} else {
				// Use current time if cluster is still running
				endTime = time.Now().UTC()
			}

			cost, err := GetClusterCost(ctx, cfg, clusterID, startTime, endTime)
			if err != nil {
				util.Debug("Failed to get cost for cluster %s: %v", clusterID, err)
				cost = -1 // Use -1 to indicate error
			}

			costChan <- struct {
				clusterID string
				cost      float64
			}{clusterID, cost}
		}(cluster)
	}

	// Collect results
	for i := 0; i < len(clusters); i++ {
		result := <-costChan
		costs[result.clusterID] = result.cost
	}

	close(costChan)
	return costs
}
