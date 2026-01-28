package aws

import (
	"context"
	"fmt"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/ecs"
	"github.com/aws/aws-sdk-go-v2/service/ecs/types"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// ECSClient wraps the AWS ECS client
type ECSClient struct {
	client  *ecs.Client
	config  aws.Config
	profile string
	region  string
}

// NewECSClient creates a new ECS client with the specified AWS config
func NewECSClient(cfg aws.Config, profile string) *ECSClient {
	return &ECSClient{
		client:  ecs.NewFromConfig(cfg),
		config:  cfg,
		profile: profile,
		region:  cfg.Region,
	}
}

// DescribeService retrieves detailed information about an ECS service
func (c *ECSClient) DescribeService(ctx context.Context, clusterName, serviceName string) (*types.Service, error) {
	util.Debug("Describing ECS service: %s in cluster: %s", serviceName, clusterName)

	input := &ecs.DescribeServicesInput{
		Cluster:  aws.String(clusterName),
		Services: []string{serviceName},
	}

	result, err := c.client.DescribeServices(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to describe ECS service '%s' in cluster '%s'", serviceName, clusterName),
			err,
		)
	}

	if len(result.Services) == 0 {
		return nil, fmt.Errorf("service '%s' not found in cluster '%s'", serviceName, clusterName)
	}

	if len(result.Failures) > 0 {
		failure := result.Failures[0]
		return nil, fmt.Errorf("failed to describe service: %s - %s", *failure.Reason, *failure.Arn)
	}

	return &result.Services[0], nil
}

// ListTasks lists all tasks for a given service
func (c *ECSClient) ListTasks(ctx context.Context, clusterName, serviceName string, desiredStatus types.DesiredStatus) ([]string, error) {
	util.Debug("Listing tasks for service: %s (status: %s)", serviceName, desiredStatus)

	input := &ecs.ListTasksInput{
		Cluster:       aws.String(clusterName),
		ServiceName:   aws.String(serviceName),
		DesiredStatus: desiredStatus,
	}

	result, err := c.client.ListTasks(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to list tasks for service '%s'", serviceName),
			err,
		)
	}

	return result.TaskArns, nil
}

// DescribeTasks retrieves detailed information about tasks
func (c *ECSClient) DescribeTasks(ctx context.Context, clusterName string, taskArns []string) ([]types.Task, error) {
	if len(taskArns) == 0 {
		return []types.Task{}, nil
	}

	util.Debug("Describing %d tasks in cluster: %s", len(taskArns), clusterName)

	input := &ecs.DescribeTasksInput{
		Cluster: aws.String(clusterName),
		Tasks:   taskArns,
		Include: []types.TaskField{types.TaskFieldTags},
	}

	result, err := c.client.DescribeTasks(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to describe tasks in cluster '%s'", clusterName),
			err,
		)
	}

	return result.Tasks, nil
}

// DescribeTaskDefinition retrieves the task definition details
func (c *ECSClient) DescribeTaskDefinition(ctx context.Context, taskDefinitionArn string) (*types.TaskDefinition, error) {
	util.Debug("Describing task definition: %s", taskDefinitionArn)

	input := &ecs.DescribeTaskDefinitionInput{
		TaskDefinition: aws.String(taskDefinitionArn),
	}

	result, err := c.client.DescribeTaskDefinition(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to describe task definition '%s'", taskDefinitionArn),
			err,
		)
	}

	return result.TaskDefinition, nil
}

// ListClusters lists all ECS clusters
func (c *ECSClient) ListClusters(ctx context.Context) ([]string, error) {
	util.Debug("Listing ECS clusters")

	input := &ecs.ListClustersInput{}

	result, err := c.client.ListClusters(ctx, input)
	if err != nil {
		return nil, util.AWSError("failed to list ECS clusters", err)
	}

	return result.ClusterArns, nil
}

// DescribeCluster retrieves cluster information
func (c *ECSClient) DescribeCluster(ctx context.Context, clusterName string) (*types.Cluster, error) {
	util.Debug("Describing cluster: %s", clusterName)

	input := &ecs.DescribeClustersInput{
		Clusters: []string{clusterName},
	}

	result, err := c.client.DescribeClusters(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to describe cluster '%s'", clusterName),
			err,
		)
	}

	if len(result.Clusters) == 0 {
		return nil, fmt.Errorf("cluster '%s' not found", clusterName)
	}

	return &result.Clusters[0], nil
}
