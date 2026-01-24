package aws

import (
	"context"
	"fmt"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/ec2"
	"github.com/aws/aws-sdk-go-v2/service/ec2/types"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// EC2Client wraps the AWS EC2 client
type EC2Client struct {
	client  *ec2.Client
	config  aws.Config
	profile string
	region  string
}

// NewEC2Client creates a new EC2 client with the specified AWS config
func NewEC2Client(cfg aws.Config, profile string) *EC2Client {
	return &EC2Client{
		client:  ec2.NewFromConfig(cfg),
		config:  cfg,
		profile: profile,
		region:  cfg.Region,
	}
}

// DescribeSubnets retrieves subnet information
func (c *EC2Client) DescribeSubnets(ctx context.Context, subnetIDs []string) ([]types.Subnet, error) {
	util.Debug("Describing %d subnets", len(subnetIDs))

	input := &ec2.DescribeSubnetsInput{
		SubnetIds: subnetIDs,
	}

	result, err := c.client.DescribeSubnets(ctx, input)
	if err != nil {
		return nil, util.AWSError("failed to describe subnets", err)
	}

	return result.Subnets, nil
}

// DescribeVpcs retrieves VPC information
func (c *EC2Client) DescribeVpcs(ctx context.Context, vpcIDs []string) ([]types.Vpc, error) {
	util.Debug("Describing %d VPCs", len(vpcIDs))

	input := &ec2.DescribeVpcsInput{
		VpcIds: vpcIDs,
	}

	result, err := c.client.DescribeVpcs(ctx, input)
	if err != nil {
		return nil, util.AWSError("failed to describe VPCs", err)
	}

	return result.Vpcs, nil
}

// DescribeNatGateways retrieves NAT Gateway information
func (c *EC2Client) DescribeNatGateways(ctx context.Context, vpcID string) ([]types.NatGateway, error) {
	util.Debug("Describing NAT Gateways for VPC: %s", vpcID)

	input := &ec2.DescribeNatGatewaysInput{
		Filter: []types.Filter{
			{
				Name:   aws.String("vpc-id"),
				Values: []string{vpcID},
			},
		},
	}

	result, err := c.client.DescribeNatGateways(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to describe NAT Gateways for VPC '%s'", vpcID),
			err,
		)
	}

	return result.NatGateways, nil
}

// DescribeVpcEndpoints retrieves VPC endpoint information
func (c *EC2Client) DescribeVpcEndpoints(ctx context.Context, vpcID string) ([]types.VpcEndpoint, error) {
	util.Debug("Describing VPC Endpoints for VPC: %s", vpcID)

	input := &ec2.DescribeVpcEndpointsInput{
		Filters: []types.Filter{
			{
				Name:   aws.String("vpc-id"),
				Values: []string{vpcID},
			},
		},
	}

	result, err := c.client.DescribeVpcEndpoints(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to describe VPC Endpoints for VPC '%s'", vpcID),
			err,
		)
	}

	return result.VpcEndpoints, nil
}

// DescribeSecurityGroups retrieves security group information
func (c *EC2Client) DescribeSecurityGroups(ctx context.Context, securityGroupIDs []string) ([]types.SecurityGroup, error) {
	util.Debug("Describing %d security groups", len(securityGroupIDs))

	input := &ec2.DescribeSecurityGroupsInput{
		GroupIds: securityGroupIDs,
	}

	result, err := c.client.DescribeSecurityGroups(ctx, input)
	if err != nil {
		return nil, util.AWSError("failed to describe security groups", err)
	}

	return result.SecurityGroups, nil
}
