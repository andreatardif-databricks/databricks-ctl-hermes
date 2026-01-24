package aws

import (
	"context"
	"net"
	"net/http"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/route53"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// Route53Client wraps the AWS Route53 client
type Route53Client struct {
	client  *route53.Client
	config  aws.Config
	profile string
	region  string
}

// NewRoute53Client creates a new Route53 client with the specified AWS config
func NewRoute53Client(cfg aws.Config, profile string) *Route53Client {
	return &Route53Client{
		client:  route53.NewFromConfig(cfg),
		config:  cfg,
		profile: profile,
		region:  cfg.Region,
	}
}

// DNSInfo holds DNS resolution information
type DNSInfo struct {
	Domain    string
	Resolves  bool
	Addresses []string
	Error     error
}

// TestDNSResolution tests DNS resolution for a domain
func (c *Route53Client) TestDNSResolution(ctx context.Context, domain string) *DNSInfo {
	util.Debug("Testing DNS resolution for: %s", domain)

	info := &DNSInfo{
		Domain: domain,
	}

	addrs, err := net.LookupHost(domain)
	if err != nil {
		info.Resolves = false
		info.Error = err
		return info
	}

	info.Resolves = true
	info.Addresses = addrs
	return info
}

// EndpointHealth holds endpoint health check information
type EndpointHealth struct {
	URL          string
	Accessible   bool
	StatusCode   int
	ResponseTime time.Duration
	Error        error
	ResponseBody string
}

// TestEndpoint tests HTTP endpoint accessibility
func TestEndpoint(ctx context.Context, url string, timeout time.Duration) *EndpointHealth {
	util.Debug("Testing endpoint: %s", url)

	health := &EndpointHealth{
		URL: url,
	}

	client := &http.Client{
		Timeout: timeout,
	}

	start := time.Now()
	req, err := http.NewRequestWithContext(ctx, "GET", url, nil)
	if err != nil {
		health.Error = err
		return health
	}

	resp, err := client.Do(req)
	health.ResponseTime = time.Since(start)

	if err != nil {
		health.Accessible = false
		health.Error = err
		return health
	}
	defer resp.Body.Close()

	health.Accessible = true
	health.StatusCode = resp.StatusCode

	// Read a small portion of the response body
	buf := make([]byte, 1024)
	n, _ := resp.Body.Read(buf)
	if n > 0 {
		health.ResponseBody = string(buf[:n])
	}

	return health
}
