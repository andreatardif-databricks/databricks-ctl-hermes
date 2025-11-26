package privateai

import (
	"context"
	"fmt"
	"strings"
	"sync"
	"time"

	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/ecs/types"

	"github.com/CrisisTextLine/dataops-cli/services/aws"
	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// HealthReport contains comprehensive health information for a Private AI deployment
type HealthReport struct {
	Environment   string              `json:"environment"`
	GeneratedAt   time.Time           `json:"generated_at"`
	OverallStatus string              `json:"overall_status"`
	Warnings      []string            `json:"warnings,omitempty"`
	Errors        []string            `json:"errors,omitempty"`
	ECSService    *ECSServiceHealth   `json:"ecs_service"`
	Tasks         *TaskHealth         `json:"tasks"`
	LoadBalancer  *LoadBalancerHealth `json:"load_balancer,omitempty"`
	Network       *NetworkHealth      `json:"network,omitempty"`
	Image         *ImageHealth        `json:"image"`
	DNS           *DNSHealth          `json:"dns,omitempty"`
}

// ECSServiceHealth contains ECS service status information
type ECSServiceHealth struct {
	ClusterName    string    `json:"cluster_name"`
	ServiceName    string    `json:"service_name"`
	Status         string    `json:"status"`
	DesiredCount   int32     `json:"desired_count"`
	RunningCount   int32     `json:"running_count"`
	PendingCount   int32     `json:"pending_count"`
	LastDeployment time.Time `json:"last_deployment,omitempty"`
	DaysSince      int       `json:"days_since_deployment,omitempty"`
}

// TaskHealth contains task-level health information
type TaskHealth struct {
	TaskDefinition string   `json:"task_definition"`
	RunningTasks   int      `json:"running_tasks"`
	TaskARNs       []string `json:"task_arns,omitempty"`
	RecentFailures int      `json:"recent_failures"`
}

// LoadBalancerHealth contains load balancer health information
type LoadBalancerHealth struct {
	TargetGroupARN   string `json:"target_group_arn,omitempty"`
	HealthyTargets   int    `json:"healthy_targets"`
	UnhealthyTargets int    `json:"unhealthy_targets"`
	TotalTargets     int    `json:"total_targets"`
}

// NetworkHealth contains network configuration and status
type NetworkHealth struct {
	VPCID           string   `json:"vpc_id"`
	VPCCidr         string   `json:"vpc_cidr,omitempty"`
	Subnets         []string `json:"subnets"`
	NATGatewayCount int      `json:"nat_gateway_count"`
	NATGatewayState string   `json:"nat_gateway_state,omitempty"`
	VPCEndpoints    int      `json:"vpc_endpoints"`
	PublicIPEnabled bool     `json:"public_ip_enabled"`
}

// ImageHealth contains container image information
type ImageHealth struct {
	Repository    string    `json:"repository"`
	Tag           string    `json:"tag"`
	PushedAt      time.Time `json:"pushed_at,omitempty"`
	AgeDays       int       `json:"age_days,omitempty"`
	IsPlaceholder bool      `json:"is_placeholder"`
}

// DNSHealth contains DNS and endpoint health information
type DNSHealth struct {
	Domain       string        `json:"domain"`
	Resolves     bool          `json:"resolves"`
	Addresses    []string      `json:"addresses,omitempty"`
	EndpointTest *EndpointTest `json:"endpoint_test,omitempty"`
}

// EndpointTest contains endpoint health check results
type EndpointTest struct {
	URL          string  `json:"url"`
	Accessible   bool    `json:"accessible"`
	StatusCode   int     `json:"status_code,omitempty"`
	ResponseTime float64 `json:"response_time_ms,omitempty"`
	Error        string  `json:"error,omitempty"`
}

// GenerateHealthReport generates a comprehensive health report for a Private AI environment
func GenerateHealthReport(ctx context.Context, environmentName string, cfg *Config) (*HealthReport, error) {
	env, err := cfg.GetEnvironment(environmentName)
	if err != nil {
		return nil, err
	}

	util.Debug("Generating health report for environment: %s", environmentName)

	report := &HealthReport{
		Environment: environmentName,
		GeneratedAt: time.Now(),
		Warnings:    []string{},
		Errors:      []string{},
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
	elbClient := aws.NewELBv2Client(awsCfg, env.AWSProfile)
	route53Client := aws.NewRoute53Client(awsCfg, env.AWSProfile)

	// Phase 1: Check ECS service health (required for subsequent checks)
	if err := checkECSServiceHealth(ctx, ecsClient, env, report); err != nil {
		report.Errors = append(report.Errors, fmt.Sprintf("ECS service check failed: %v", err))
		// Return early if we can't get service info
		return report, nil
	}

	// Phase 2: Run independent checks in parallel using goroutines
	type checkResult struct {
		name string
		err  error
		warn bool // true if error should be a warning, false if error
	}

	results := make(chan checkResult, 4)
	var wg sync.WaitGroup

	// Task health check (depends on service but can run in parallel with others)
	wg.Add(1)
	go func() {
		defer wg.Done()
		err := checkTaskHealth(ctx, ecsClient, env, report)
		results <- checkResult{name: "Task health", err: err, warn: false}
	}()

	// Load balancer health check (independent)
	wg.Add(1)
	go func() {
		defer wg.Done()
		err := checkLoadBalancerHealth(ctx, ecsClient, elbClient, env, report)
		results <- checkResult{name: "Load balancer", err: err, warn: true}
	}()

	// Network health check (independent)
	wg.Add(1)
	go func() {
		defer wg.Done()
		err := checkNetworkHealth(ctx, ecsClient, ec2Client, env, report)
		results <- checkResult{name: "Network", err: err, warn: true}
	}()

	// DNS health check (independent)
	wg.Add(1)
	go func() {
		defer wg.Done()
		checkDNSHealth(ctx, route53Client, env, report)
		results <- checkResult{name: "DNS", err: nil, warn: false}
	}()

	// Close results channel when all goroutines complete
	go func() {
		wg.Wait()
		close(results)
	}()

	// Collect results
	for result := range results {
		if result.err != nil {
			if result.warn {
				report.Warnings = append(report.Warnings, fmt.Sprintf("%s check failed: %v", result.name, result.err))
			} else {
				report.Errors = append(report.Errors, fmt.Sprintf("%s check failed: %v", result.name, result.err))
			}
		}
	}

	// Determine overall status
	if len(report.Errors) > 0 {
		report.OverallStatus = "UNHEALTHY"
	} else if len(report.Warnings) > 0 {
		report.OverallStatus = "DEGRADED"
	} else {
		report.OverallStatus = "HEALTHY"
	}

	return report, nil
}

func checkECSServiceHealth(ctx context.Context, ecsClient *aws.ECSClient, env *Environment, report *HealthReport) error {
	service, err := ecsClient.DescribeService(ctx, env.ClusterName, env.ServiceName)
	if err != nil {
		return err
	}

	report.ECSService = &ECSServiceHealth{
		ClusterName:  env.ClusterName,
		ServiceName:  env.ServiceName,
		Status:       *service.Status,
		DesiredCount: service.DesiredCount,
		RunningCount: service.RunningCount,
		PendingCount: service.PendingCount,
	}

	// Get last deployment time
	if len(service.Deployments) > 0 {
		for _, deployment := range service.Deployments {
			if *deployment.Status == "PRIMARY" && deployment.CreatedAt != nil {
				report.ECSService.LastDeployment = *deployment.CreatedAt
				daysSince := int(time.Since(*deployment.CreatedAt).Hours() / 24)
				report.ECSService.DaysSince = daysSince
				break
			}
		}
	}

	// Check if service is healthy
	if service.RunningCount < service.DesiredCount {
		report.Warnings = append(report.Warnings,
			fmt.Sprintf("Running tasks (%d) less than desired (%d)", service.RunningCount, service.DesiredCount))
	}

	if *service.Status != "ACTIVE" {
		report.Errors = append(report.Errors, fmt.Sprintf("Service status is %s (expected ACTIVE)", *service.Status))
	}

	return nil
}

func checkTaskHealth(ctx context.Context, ecsClient *aws.ECSClient, env *Environment, report *HealthReport) error {
	// Parallelize running and stopped task queries
	type taskQueryResult struct {
		runningARNs []string
		stoppedARNs []string
		err         error
	}

	resultChan := make(chan taskQueryResult, 1)

	// Query running and stopped tasks in parallel
	go func() {
		var wg sync.WaitGroup
		result := taskQueryResult{}

		wg.Add(2)

		// Get running tasks
		go func() {
			defer wg.Done()
			arns, err := ecsClient.ListTasks(ctx, env.ClusterName, env.ServiceName, types.DesiredStatusRunning)
			if err != nil {
				result.err = err
				return
			}
			result.runningARNs = arns
		}()

		// Get stopped tasks
		go func() {
			defer wg.Done()
			arns, err := ecsClient.ListTasks(ctx, env.ClusterName, env.ServiceName, types.DesiredStatusStopped)
			if err == nil {
				result.stoppedARNs = arns
			}
		}()

		wg.Wait()
		resultChan <- result
	}()

	result := <-resultChan
	if result.err != nil {
		return result.err
	}

	report.Tasks = &TaskHealth{
		RunningTasks:   len(result.runningARNs),
		TaskARNs:       result.runningARNs,
		RecentFailures: len(result.stoppedARNs),
	}

	if len(result.stoppedARNs) > 5 {
		report.Warnings = append(report.Warnings,
			fmt.Sprintf("High number of recent task failures: %d", len(result.stoppedARNs)))
	}

	// Get task definition from first running task
	if len(result.runningARNs) > 0 {
		tasks, err := ecsClient.DescribeTasks(ctx, env.ClusterName, result.runningARNs[:1])
		if err == nil && len(tasks) > 0 {
			report.Tasks.TaskDefinition = *tasks[0].TaskDefinitionArn

			// Extract and check image from task definition
			taskDef, err := ecsClient.DescribeTaskDefinition(ctx, *tasks[0].TaskDefinitionArn)
			if err == nil {
				checkImageHealth(taskDef, env, report)
			}
		}
	}

	return nil
}

func checkImageHealth(taskDef *types.TaskDefinition, env *Environment, report *HealthReport) {
	if len(taskDef.ContainerDefinitions) == 0 {
		return
	}

	// Check the main container (private-ai)
	var mainContainer *types.ContainerDefinition
	for _, container := range taskDef.ContainerDefinitions {
		if *container.Name == "private-ai" {
			mainContainer = &container
			break
		}
	}

	if mainContainer == nil {
		mainContainer = &taskDef.ContainerDefinitions[0]
	}

	image := *mainContainer.Image
	report.Image = &ImageHealth{
		Repository:    extractRepository(image),
		Tag:           extractTag(image),
		IsPlaceholder: strings.Contains(image, "IMAGE_NAME_AND_TAG_PROVIDED_BY_DEPLOY_TOOL"),
	}

	if report.Image.IsPlaceholder {
		report.Errors = append(report.Errors, "Task definition contains placeholder image - deployment required")
	}
}

func checkLoadBalancerHealth(ctx context.Context, ecsClient *aws.ECSClient, elbClient *aws.ELBv2Client, env *Environment, report *HealthReport) error {
	service, err := ecsClient.DescribeService(ctx, env.ClusterName, env.ServiceName)
	if err != nil {
		return err
	}

	// Get target group ARN from service
	if len(service.LoadBalancers) == 0 {
		return nil // No load balancer configured
	}

	targetGroupArn := *service.LoadBalancers[0].TargetGroupArn

	// Get target health
	targets, err := elbClient.DescribeTargetHealth(ctx, targetGroupArn)
	if err != nil {
		return err
	}

	report.LoadBalancer = &LoadBalancerHealth{
		TargetGroupARN: targetGroupArn,
		TotalTargets:   len(targets),
	}

	for _, target := range targets {
		if target.TargetHealth.State == "healthy" {
			report.LoadBalancer.HealthyTargets++
		} else {
			report.LoadBalancer.UnhealthyTargets++
		}
	}

	if report.LoadBalancer.UnhealthyTargets > 0 {
		report.Warnings = append(report.Warnings,
			fmt.Sprintf("Unhealthy targets: %d/%d", report.LoadBalancer.UnhealthyTargets, report.LoadBalancer.TotalTargets))
	}

	return nil
}

func checkNetworkHealth(ctx context.Context, ecsClient *aws.ECSClient, ec2Client *aws.EC2Client, env *Environment, report *HealthReport) error {
	service, err := ecsClient.DescribeService(ctx, env.ClusterName, env.ServiceName)
	if err != nil {
		return err
	}

	if service.NetworkConfiguration == nil || service.NetworkConfiguration.AwsvpcConfiguration == nil {
		return nil
	}

	awsVpcConfig := service.NetworkConfiguration.AwsvpcConfiguration

	report.Network = &NetworkHealth{
		Subnets:         awsVpcConfig.Subnets,
		PublicIPEnabled: awsVpcConfig.AssignPublicIp == "ENABLED",
	}

	// Get VPC ID from subnet first (required for subsequent calls)
	if len(awsVpcConfig.Subnets) == 0 {
		return nil
	}

	subnets, err := ec2Client.DescribeSubnets(ctx, awsVpcConfig.Subnets)
	if err != nil || len(subnets) == 0 {
		return nil
	}

	vpcID := *subnets[0].VpcId
	report.Network.VPCID = vpcID

	// Parallelize VPC, NAT Gateway, and VPC Endpoints queries
	type networkResult struct {
		vpcCidr         string
		natGatewayCount int
		natGatewayState string
		vpcEndpoints    int
	}

	resultChan := make(chan networkResult, 1)

	go func() {
		var wg sync.WaitGroup
		result := networkResult{}

		wg.Add(3)

		// Get VPC details
		go func() {
			defer wg.Done()
			vpcs, err := ec2Client.DescribeVpcs(ctx, []string{vpcID})
			if err == nil && len(vpcs) > 0 {
				result.vpcCidr = *vpcs[0].CidrBlock
			}
		}()

		// Check NAT Gateways
		go func() {
			defer wg.Done()
			natGateways, err := ec2Client.DescribeNatGateways(ctx, vpcID)
			if err == nil {
				result.natGatewayCount = len(natGateways)
				if len(natGateways) > 0 {
					result.natGatewayState = string(natGateways[0].State)
				}
			}
		}()

		// Check VPC Endpoints
		go func() {
			defer wg.Done()
			endpoints, err := ec2Client.DescribeVpcEndpoints(ctx, vpcID)
			if err == nil {
				result.vpcEndpoints = len(endpoints)
			}
		}()

		wg.Wait()
		resultChan <- result
	}()

	result := <-resultChan

	report.Network.VPCCidr = result.vpcCidr
	report.Network.NATGatewayCount = result.natGatewayCount
	report.Network.NATGatewayState = result.natGatewayState
	report.Network.VPCEndpoints = result.vpcEndpoints

	if result.natGatewayState != "" && result.natGatewayState != "available" {
		report.Warnings = append(report.Warnings,
			fmt.Sprintf("NAT Gateway state: %s (expected: available)", result.natGatewayState))
	}

	if report.Network.PublicIPEnabled {
		report.Warnings = append(report.Warnings, "Public IP assignment is enabled (should be disabled for private subnets)")
	}

	return nil
}

func checkDNSHealth(ctx context.Context, route53Client *aws.Route53Client, env *Environment, report *HealthReport) {
	// Separate hostname from port for DNS resolution
	// Domain might be "example.com" or "example.com:443"
	hostname := env.Domain
	if strings.Contains(env.Domain, ":") {
		parts := strings.Split(env.Domain, ":")
		hostname = parts[0]
	}

	// DNS resolution should only use the hostname (no port)
	dnsInfo := route53Client.TestDNSResolution(ctx, hostname)

	report.DNS = &DNSHealth{
		Domain:    env.Domain, // Keep full domain:port for display
		Resolves:  dnsInfo.Resolves,
		Addresses: dnsInfo.Addresses,
	}

	if !dnsInfo.Resolves {
		report.Warnings = append(report.Warnings, fmt.Sprintf("DNS resolution failed for %s", hostname))
		return
	}

	// Build endpoint URL with port if specified
	endpointURL := fmt.Sprintf("https://%s/diagnostics", env.Domain)
	// If domain already has port, use it as-is; otherwise default HTTPS behavior (443)

	endpointHealth := aws.TestEndpoint(ctx, endpointURL, 2*time.Second)

	report.DNS.EndpointTest = &EndpointTest{
		URL:        endpointURL,
		Accessible: endpointHealth.Accessible,
	}

	if endpointHealth.Accessible {
		report.DNS.EndpointTest.StatusCode = endpointHealth.StatusCode
		report.DNS.EndpointTest.ResponseTime = float64(endpointHealth.ResponseTime.Milliseconds())

		if endpointHealth.StatusCode != 200 {
			report.Warnings = append(report.Warnings,
				fmt.Sprintf("Endpoint returned HTTP %d (expected 200)", endpointHealth.StatusCode))
		}
	} else {
		report.DNS.EndpointTest.Error = endpointHealth.Error.Error()
		report.Warnings = append(report.Warnings, fmt.Sprintf("Endpoint not accessible: %v", endpointHealth.Error))
	}
}

func extractRepository(image string) string {
	// Extract repository from image string (e.g., "account.dkr.ecr.region.amazonaws.com/repo:tag" -> "repo")
	parts := strings.Split(image, "/")
	if len(parts) > 0 {
		lastPart := parts[len(parts)-1]
		repoParts := strings.Split(lastPart, ":")
		return repoParts[0]
	}
	return image
}

func extractTag(image string) string {
	// Extract tag from image string
	parts := strings.Split(image, ":")
	if len(parts) > 1 {
		return parts[len(parts)-1]
	}
	return "latest"
}
