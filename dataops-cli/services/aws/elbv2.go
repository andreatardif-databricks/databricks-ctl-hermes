package aws

import (
	"context"
	"fmt"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/elasticloadbalancingv2"
	"github.com/aws/aws-sdk-go-v2/service/elasticloadbalancingv2/types"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// ELBv2Client wraps the AWS Elastic Load Balancing v2 client
type ELBv2Client struct {
	client  *elasticloadbalancingv2.Client
	config  aws.Config
	profile string
	region  string
}

// NewELBv2Client creates a new ELBv2 client with the specified AWS config
func NewELBv2Client(cfg aws.Config, profile string) *ELBv2Client {
	return &ELBv2Client{
		client:  elasticloadbalancingv2.NewFromConfig(cfg),
		config:  cfg,
		profile: profile,
		region:  cfg.Region,
	}
}

// DescribeTargetHealth retrieves target health for a target group
func (c *ELBv2Client) DescribeTargetHealth(ctx context.Context, targetGroupArn string) ([]types.TargetHealthDescription, error) {
	util.Debug("Describing target health for target group: %s", targetGroupArn)

	input := &elasticloadbalancingv2.DescribeTargetHealthInput{
		TargetGroupArn: aws.String(targetGroupArn),
	}

	result, err := c.client.DescribeTargetHealth(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to describe target health for target group '%s'", targetGroupArn),
			err,
		)
	}

	return result.TargetHealthDescriptions, nil
}

// DescribeTargetGroups retrieves target group information
func (c *ELBv2Client) DescribeTargetGroups(ctx context.Context, targetGroupArns []string) ([]types.TargetGroup, error) {
	util.Debug("Describing %d target groups", len(targetGroupArns))

	input := &elasticloadbalancingv2.DescribeTargetGroupsInput{
		TargetGroupArns: targetGroupArns,
	}

	result, err := c.client.DescribeTargetGroups(ctx, input)
	if err != nil {
		return nil, util.AWSError("failed to describe target groups", err)
	}

	return result.TargetGroups, nil
}

// DescribeLoadBalancers retrieves load balancer information
func (c *ELBv2Client) DescribeLoadBalancers(ctx context.Context, loadBalancerArns []string) ([]types.LoadBalancer, error) {
	util.Debug("Describing %d load balancers", len(loadBalancerArns))

	input := &elasticloadbalancingv2.DescribeLoadBalancersInput{
		LoadBalancerArns: loadBalancerArns,
	}

	result, err := c.client.DescribeLoadBalancers(ctx, input)
	if err != nil {
		return nil, util.AWSError("failed to describe load balancers", err)
	}

	return result.LoadBalancers, nil
}
