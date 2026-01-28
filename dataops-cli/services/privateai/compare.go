package privateai

import (
	"context"
	"fmt"
	"sync"
	"time"

	"github.com/aws/aws-sdk-go-v2/config"

	"github.com/CrisisTextLine/dataops-cli/services/aws"
	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// ComparisonReport contains comparison data for multiple environments
type ComparisonReport struct {
	Environments []string                        `json:"environments"`
	GeneratedAt  time.Time                       `json:"generated_at"`
	Comparisons  map[string]*EnvironmentSnapshot `json:"comparisons"`
}

// EnvironmentSnapshot contains a snapshot of an environment's configuration
type EnvironmentSnapshot struct {
	Environment    string           `json:"environment"`
	ECSService     *ServiceSnapshot `json:"ecs_service,omitempty"`
	TaskDefinition *TaskDefSnapshot `json:"task_definition,omitempty"`
	Network        *NetworkSnapshot `json:"network,omitempty"`
	Image          *ImageSnapshot   `json:"image,omitempty"`
	Error          string           `json:"error,omitempty"`
}

// ServiceSnapshot contains ECS service configuration
type ServiceSnapshot struct {
	ClusterName  string    `json:"cluster_name"`
	ServiceName  string    `json:"service_name"`
	Status       string    `json:"status"`
	DesiredCount int32     `json:"desired_count"`
	RunningCount int32     `json:"running_count"`
	LaunchType   string    `json:"launch_type,omitempty"`
	LastDeployed time.Time `json:"last_deployed,omitempty"`
}

// TaskDefSnapshot contains task definition configuration
type TaskDefSnapshot struct {
	Family          string            `json:"family"`
	Revision        int32             `json:"revision"`
	CPU             string            `json:"cpu"`
	Memory          string            `json:"memory"`
	Image           string            `json:"image"`
	EnvironmentVars map[string]string `json:"environment_vars,omitempty"`
	ContainerCount  int               `json:"container_count"`
}

// NetworkSnapshot contains network configuration
type NetworkSnapshot struct {
	VPCID           string   `json:"vpc_id"`
	Subnets         []string `json:"subnets"`
	SecurityGroups  []string `json:"security_groups"`
	PublicIPEnabled bool     `json:"public_ip_enabled"`
}

// ImageSnapshot contains image information
type ImageSnapshot struct {
	Repository string    `json:"repository"`
	Tag        string    `json:"tag"`
	PushedAt   time.Time `json:"pushed_at,omitempty"`
	SizeBytes  int64     `json:"size_bytes,omitempty"`
}

// CompareEnvironments generates a comparison report for multiple environments
func CompareEnvironments(ctx context.Context, environmentNames []string, cfg *Config) (*ComparisonReport, error) {
	util.Debug("Comparing %d environments: %v", len(environmentNames), environmentNames)

	report := &ComparisonReport{
		Environments: environmentNames,
		GeneratedAt:  time.Now(),
		Comparisons:  make(map[string]*EnvironmentSnapshot),
	}

	// Parallelize environment snapshot captures
	type snapshotResult struct {
		envName  string
		snapshot *EnvironmentSnapshot
	}

	resultChan := make(chan snapshotResult, len(environmentNames))
	var wg sync.WaitGroup

	for _, envName := range environmentNames {
		wg.Add(1)
		go func(name string) {
			defer wg.Done()
			snapshot, err := captureEnvironmentSnapshot(ctx, name, cfg)
			if err != nil {
				// Don't fail the entire comparison if one environment fails
				snapshot = &EnvironmentSnapshot{
					Environment: name,
					Error:       err.Error(),
				}
			}
			resultChan <- snapshotResult{envName: name, snapshot: snapshot}
		}(envName)
	}

	// Close channel when all goroutines complete
	go func() {
		wg.Wait()
		close(resultChan)
	}()

	// Collect results
	for result := range resultChan {
		report.Comparisons[result.envName] = result.snapshot
	}

	return report, nil
}

func captureEnvironmentSnapshot(ctx context.Context, environmentName string, cfg *Config) (*EnvironmentSnapshot, error) {
	env, err := cfg.GetEnvironment(environmentName)
	if err != nil {
		return nil, err
	}

	util.Debug("Capturing snapshot for environment: %s", environmentName)

	snapshot := &EnvironmentSnapshot{
		Environment: environmentName,
	}

	// Load AWS config
	awsCfg, err := config.LoadDefaultConfig(ctx,
		config.WithSharedConfigProfile(env.AWSProfile),
		config.WithRegion(env.Region),
	)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to load AWS config for profile '%s'", env.AWSProfile),
			err,
		)
	}

	// Create AWS clients
	ecsClient := aws.NewECSClient(awsCfg, env.AWSProfile)
	ec2Client := aws.NewEC2Client(awsCfg, env.AWSProfile)

	// Capture ECS service snapshot
	if err := captureServiceSnapshot(ctx, ecsClient, env, snapshot); err != nil {
		return nil, fmt.Errorf("failed to capture service snapshot: %w", err)
	}

	// Capture task definition snapshot
	if err := captureTaskDefSnapshot(ctx, ecsClient, env, snapshot); err != nil {
		return nil, fmt.Errorf("failed to capture task definition snapshot: %w", err)
	}

	// Capture network snapshot
	if err := captureNetworkSnapshot(ctx, ecsClient, ec2Client, env, snapshot); err != nil {
		// Network snapshot is optional
		util.Debug("Failed to capture network snapshot: %v", err)
	}

	return snapshot, nil
}

func captureServiceSnapshot(ctx context.Context, ecsClient *aws.ECSClient, env *Environment, snapshot *EnvironmentSnapshot) error {
	service, err := ecsClient.DescribeService(ctx, env.ClusterName, env.ServiceName)
	if err != nil {
		return err
	}

	snapshot.ECSService = &ServiceSnapshot{
		ClusterName:  env.ClusterName,
		ServiceName:  env.ServiceName,
		Status:       *service.Status,
		DesiredCount: service.DesiredCount,
		RunningCount: service.RunningCount,
		LaunchType:   string(service.LaunchType),
	}

	// Get last deployment time
	if len(service.Deployments) > 0 {
		for _, deployment := range service.Deployments {
			if *deployment.Status == "PRIMARY" && deployment.CreatedAt != nil {
				snapshot.ECSService.LastDeployed = *deployment.CreatedAt
				break
			}
		}
	}

	return nil
}

func captureTaskDefSnapshot(ctx context.Context, ecsClient *aws.ECSClient, env *Environment, snapshot *EnvironmentSnapshot) error {
	// Get current task definition from service
	service, err := ecsClient.DescribeService(ctx, env.ClusterName, env.ServiceName)
	if err != nil {
		return err
	}

	taskDef, err := ecsClient.DescribeTaskDefinition(ctx, *service.TaskDefinition)
	if err != nil {
		return err
	}

	snapshot.TaskDefinition = &TaskDefSnapshot{
		Family:          *taskDef.Family,
		Revision:        taskDef.Revision,
		CPU:             *taskDef.Cpu,
		Memory:          *taskDef.Memory,
		ContainerCount:  len(taskDef.ContainerDefinitions),
		EnvironmentVars: make(map[string]string),
	}

	// Extract main container image and environment variables
	for _, container := range taskDef.ContainerDefinitions {
		if *container.Name == "private-ai" {
			snapshot.TaskDefinition.Image = *container.Image

			// Capture environment variables
			for _, envVar := range container.Environment {
				snapshot.TaskDefinition.EnvironmentVars[*envVar.Name] = *envVar.Value
			}

			// Extract image details
			snapshot.Image = &ImageSnapshot{
				Repository: extractRepository(*container.Image),
				Tag:        extractTag(*container.Image),
			}
			break
		}
	}

	return nil
}

func captureNetworkSnapshot(ctx context.Context, ecsClient *aws.ECSClient, ec2Client *aws.EC2Client, env *Environment, snapshot *EnvironmentSnapshot) error {
	service, err := ecsClient.DescribeService(ctx, env.ClusterName, env.ServiceName)
	if err != nil {
		return err
	}

	if service.NetworkConfiguration == nil || service.NetworkConfiguration.AwsvpcConfiguration == nil {
		return nil
	}

	awsVpcConfig := service.NetworkConfiguration.AwsvpcConfiguration

	snapshot.Network = &NetworkSnapshot{
		Subnets:         awsVpcConfig.Subnets,
		SecurityGroups:  awsVpcConfig.SecurityGroups,
		PublicIPEnabled: awsVpcConfig.AssignPublicIp == "ENABLED",
	}

	// Get VPC ID from subnet
	if len(awsVpcConfig.Subnets) > 0 {
		subnets, err := ec2Client.DescribeSubnets(ctx, awsVpcConfig.Subnets)
		if err == nil && len(subnets) > 0 {
			snapshot.Network.VPCID = *subnets[0].VpcId
		}
	}

	return nil
}
