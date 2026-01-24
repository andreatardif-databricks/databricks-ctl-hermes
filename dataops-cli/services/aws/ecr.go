package aws

import (
	"context"
	"fmt"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/ecr"
	"github.com/aws/aws-sdk-go-v2/service/ecr/types"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// ECRClient wraps the AWS ECR client
type ECRClient struct {
	client  *ecr.Client
	config  aws.Config
	profile string
	region  string
}

// NewECRClient creates a new ECR client with the specified AWS config
func NewECRClient(cfg aws.Config, profile string) *ECRClient {
	return &ECRClient{
		client:  ecr.NewFromConfig(cfg),
		config:  cfg,
		profile: profile,
		region:  cfg.Region,
	}
}

// DescribeImages retrieves image details from ECR
func (c *ECRClient) DescribeImages(ctx context.Context, repositoryName string, imageTag *string) ([]types.ImageDetail, error) {
	util.Debug("Describing images in repository: %s", repositoryName)

	input := &ecr.DescribeImagesInput{
		RepositoryName: aws.String(repositoryName),
	}

	if imageTag != nil {
		input.ImageIds = []types.ImageIdentifier{
			{ImageTag: imageTag},
		}
	}

	result, err := c.client.DescribeImages(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to describe images in repository '%s'", repositoryName),
			err,
		)
	}

	return result.ImageDetails, nil
}

// GetImageByTag retrieves a specific image by tag
func (c *ECRClient) GetImageByTag(ctx context.Context, repositoryName, imageTag string) (*types.ImageDetail, error) {
	images, err := c.DescribeImages(ctx, repositoryName, aws.String(imageTag))
	if err != nil {
		return nil, err
	}

	if len(images) == 0 {
		return nil, fmt.Errorf("image with tag '%s' not found in repository '%s'", imageTag, repositoryName)
	}

	return &images[0], nil
}

// ListImages lists all images in a repository
func (c *ECRClient) ListImages(ctx context.Context, repositoryName string, maxResults int32) ([]types.ImageDetail, error) {
	util.Debug("Listing images in repository: %s (max: %d)", repositoryName, maxResults)

	input := &ecr.DescribeImagesInput{
		RepositoryName: aws.String(repositoryName),
		MaxResults:     aws.Int32(maxResults),
	}

	result, err := c.client.DescribeImages(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to list images in repository '%s'", repositoryName),
			err,
		)
	}

	return result.ImageDetails, nil
}
