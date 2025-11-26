package privateai

import (
	"encoding/json"
	"fmt"
	"strings"
	"time"

	"github.com/fatih/color"
)

// FormatHealthReport formats a health report for text output
func FormatHealthReport(report *HealthReport) string {
	var sb strings.Builder

	// Header
	sb.WriteString(fmt.Sprintf("Private AI Health Report - %s\n", report.Environment))
	sb.WriteString(fmt.Sprintf("Generated: %s\n\n", report.GeneratedAt.Format("2006-01-02 15:04:05 MST")))

	// ECS Service Status
	if report.ECSService != nil {
		status := getStatusIcon(report.ECSService.Status == "ACTIVE" && report.ECSService.RunningCount == report.ECSService.DesiredCount)
		sb.WriteString(fmt.Sprintf("%s ECS SERVICE STATUS\n", status))
		sb.WriteString(fmt.Sprintf("   Cluster: %s\n", report.ECSService.ClusterName))
		sb.WriteString(fmt.Sprintf("   Service: %s\n", report.ECSService.ServiceName))
		sb.WriteString(fmt.Sprintf("   Status: %s\n", report.ECSService.Status))
		sb.WriteString(fmt.Sprintf("   Desired Tasks: %d\n", report.ECSService.DesiredCount))
		sb.WriteString(fmt.Sprintf("   Running Tasks: %d\n", report.ECSService.RunningCount))
		sb.WriteString(fmt.Sprintf("   Pending Tasks: %d\n", report.ECSService.PendingCount))
		if !report.ECSService.LastDeployment.IsZero() {
			sb.WriteString(fmt.Sprintf("   Last Deployment: %s (%d days ago)\n",
				report.ECSService.LastDeployment.Format("2006-01-02 15:04:05"),
				report.ECSService.DaysSince))
		}
		sb.WriteString("\n")
	}

	// Task Health
	if report.Tasks != nil {
		status := getStatusIcon(report.Tasks.RunningTasks > 0 && report.Tasks.RecentFailures < 5)
		sb.WriteString(fmt.Sprintf("%s TASK HEALTH\n", status))
		if report.Tasks.TaskDefinition != "" {
			sb.WriteString(fmt.Sprintf("   Task Definition: %s\n", extractTaskDefName(report.Tasks.TaskDefinition)))
		}
		sb.WriteString(fmt.Sprintf("   Running Tasks: %d\n", report.Tasks.RunningTasks))
		if len(report.Tasks.TaskARNs) > 0 && len(report.Tasks.TaskARNs) <= 3 {
			for _, arn := range report.Tasks.TaskARNs {
				sb.WriteString(fmt.Sprintf("     - %s\n", extractTaskID(arn)))
			}
		}
		sb.WriteString(fmt.Sprintf("   Recent Failures: %d (last 24h)\n", report.Tasks.RecentFailures))
		sb.WriteString("\n")
	}

	// Load Balancer
	if report.LoadBalancer != nil {
		status := getStatusIcon(report.LoadBalancer.UnhealthyTargets == 0)
		sb.WriteString(fmt.Sprintf("%s LOAD BALANCER\n", status))
		sb.WriteString(fmt.Sprintf("   Healthy Targets: %d/%d\n",
			report.LoadBalancer.HealthyTargets, report.LoadBalancer.TotalTargets))
		if report.LoadBalancer.UnhealthyTargets > 0 {
			sb.WriteString(fmt.Sprintf("   Unhealthy Targets: %d\n", report.LoadBalancer.UnhealthyTargets))
		}
		sb.WriteString("\n")
	}

	// Network
	if report.Network != nil {
		status := getStatusIcon(!report.Network.PublicIPEnabled && report.Network.NATGatewayState == "available")
		sb.WriteString(fmt.Sprintf("%s NETWORK\n", status))
		sb.WriteString(fmt.Sprintf("   VPC: %s", report.Network.VPCID))
		if report.Network.VPCCidr != "" {
			sb.WriteString(fmt.Sprintf(" (%s)", report.Network.VPCCidr))
		}
		sb.WriteString("\n")
		sb.WriteString(fmt.Sprintf("   Subnets: %d private subnets\n", len(report.Network.Subnets)))
		if report.Network.NATGatewayCount > 0 {
			sb.WriteString(fmt.Sprintf("   NAT Gateway: %d (%s)\n",
				report.Network.NATGatewayCount, report.Network.NATGatewayState))
		}
		sb.WriteString(fmt.Sprintf("   VPC Endpoints: %d\n", report.Network.VPCEndpoints))
		sb.WriteString(fmt.Sprintf("   Public IP: %s\n", formatBool(report.Network.PublicIPEnabled)))
		sb.WriteString("\n")
	}

	// Image
	if report.Image != nil {
		status := getStatusIcon(!report.Image.IsPlaceholder)
		sb.WriteString(fmt.Sprintf("%s IMAGE\n", status))
		sb.WriteString(fmt.Sprintf("   Repository: %s\n", report.Image.Repository))
		sb.WriteString(fmt.Sprintf("   Tag: %s\n", report.Image.Tag))
		if !report.Image.PushedAt.IsZero() {
			sb.WriteString(fmt.Sprintf("   Pushed: %s\n", report.Image.PushedAt.Format("2006-01-02 15:04:05")))
			sb.WriteString(fmt.Sprintf("   Age: %d days\n", report.Image.AgeDays))
		}
		if report.Image.IsPlaceholder {
			sb.WriteString(color.RedString("   ⚠️  PLACEHOLDER IMAGE DETECTED\n"))
		}
		sb.WriteString("\n")
	}

	// DNS
	if report.DNS != nil {
		status := getStatusIcon(report.DNS.Resolves && report.DNS.EndpointTest != nil && report.DNS.EndpointTest.Accessible)
		sb.WriteString(fmt.Sprintf("%s DNS\n", status))
		sb.WriteString(fmt.Sprintf("   Domain: %s\n", report.DNS.Domain))
		sb.WriteString(fmt.Sprintf("   Resolves: %s\n", formatBool(report.DNS.Resolves)))
		if len(report.DNS.Addresses) > 0 {
			sb.WriteString(fmt.Sprintf("   Resolves To: %s\n", report.DNS.Addresses[0]))
		}
		if report.DNS.EndpointTest != nil {
			if report.DNS.EndpointTest.Accessible {
				sb.WriteString(fmt.Sprintf("   Endpoint Test: HTTP %d (%.0fms)\n",
					report.DNS.EndpointTest.StatusCode, report.DNS.EndpointTest.ResponseTime))
			} else {
				sb.WriteString(fmt.Sprintf("   Endpoint Test: Failed - %s\n", report.DNS.EndpointTest.Error))
			}
		}
		sb.WriteString("\n")
	}

	// Warnings
	if len(report.Warnings) > 0 {
		sb.WriteString(color.YellowString("⚠️  WARNINGS:\n"))
		for _, warning := range report.Warnings {
			sb.WriteString(color.YellowString("   - %s\n", warning))
		}
		sb.WriteString("\n")
	}

	// Errors
	if len(report.Errors) > 0 {
		sb.WriteString(color.RedString("❌ ERRORS:\n"))
		for _, err := range report.Errors {
			sb.WriteString(color.RedString("   - %s\n", err))
		}
		sb.WriteString("\n")
	}

	// Overall Status
	statusColor := color.GreenString
	if report.OverallStatus == "DEGRADED" {
		statusColor = color.YellowString
	} else if report.OverallStatus == "UNHEALTHY" {
		statusColor = color.RedString
	}

	sb.WriteString(statusColor("OVERALL STATUS: %s", report.OverallStatus))
	if len(report.Warnings) > 0 {
		sb.WriteString(statusColor(" (%d warnings)", len(report.Warnings)))
	}
	if len(report.Errors) > 0 {
		sb.WriteString(statusColor(" (%d errors)", len(report.Errors)))
	}
	sb.WriteString("\n")

	return sb.String()
}

// FormatComparisonReport formats a comparison report for text output
func FormatComparisonReport(report *ComparisonReport) string {
	var sb strings.Builder

	// Header with better styling
	sb.WriteString(color.CyanString("═══════════════════════════════════════════════\n"))
	sb.WriteString(color.CyanString("  Private AI Environment Comparison\n"))
	sb.WriteString(color.CyanString("═══════════════════════════════════════════════\n"))
	sb.WriteString(fmt.Sprintf("Generated: %s\n", report.GeneratedAt.Format("2006-01-02 15:04:05 MST")))
	sb.WriteString(fmt.Sprintf("Environments: %s\n\n", color.YellowString(strings.Join(report.Environments, " vs "))))

	// Check for any errors
	hasErrors := false
	for _, env := range report.Environments {
		if snap := report.Comparisons[env]; snap != nil && snap.Error != "" {
			hasErrors = true
			sb.WriteString(color.RedString("❌ Error in %s: %s\n", env, snap.Error))
		}
	}
	if hasErrors {
		sb.WriteString("\n")
	}

	// ECS Service Comparison with status icons
	sb.WriteString(color.GreenString("✅ ECS SERVICE\n"))
	sb.WriteString(formatComparisonTable(report, "service"))
	sb.WriteString("\n")

	// Task Definition Comparison
	sb.WriteString(color.GreenString("✅ TASK DEFINITION\n"))
	sb.WriteString(formatComparisonTable(report, "taskdef"))
	sb.WriteString("\n")

	// Network Comparison
	sb.WriteString(color.GreenString("✅ NETWORK\n"))
	sb.WriteString(formatComparisonTable(report, "network"))
	sb.WriteString("\n")

	// Image Comparison
	sb.WriteString(color.GreenString("✅ IMAGE\n"))
	sb.WriteString(formatComparisonTable(report, "image"))
	sb.WriteString("\n")

	// Summary of differences
	sb.WriteString(formatDifferenceSummary(report))

	return sb.String()
}

func formatComparisonTable(report *ComparisonReport, section string) string {
	var sb strings.Builder

	switch section {
	case "service":
		sb.WriteString(fmt.Sprintf("%-25s", "Field"))
		for _, env := range report.Environments {
			sb.WriteString(fmt.Sprintf("%-30s", env))
		}
		sb.WriteString("\n")
		sb.WriteString(strings.Repeat("─", 25+30*len(report.Environments)) + "\n")

		// Status
		sb.WriteString(fmt.Sprintf("%-25s", "Status"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.ECSService != nil {
				sb.WriteString(fmt.Sprintf("%-30s", snap.ECSService.Status))
			} else {
				sb.WriteString(fmt.Sprintf("%-30s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Desired Count
		sb.WriteString(fmt.Sprintf("%-25s", "Desired Count"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.ECSService != nil {
				sb.WriteString(fmt.Sprintf("%-30d", snap.ECSService.DesiredCount))
			} else {
				sb.WriteString(fmt.Sprintf("%-30s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Running Count
		sb.WriteString(fmt.Sprintf("%-25s", "Running Count"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.ECSService != nil {
				sb.WriteString(fmt.Sprintf("%-30d", snap.ECSService.RunningCount))
			} else {
				sb.WriteString(fmt.Sprintf("%-30s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Last Deployed
		sb.WriteString(fmt.Sprintf("%-25s", "Last Deployed"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.ECSService != nil && !snap.ECSService.LastDeployed.IsZero() {
				daysAgo := int(time.Since(snap.ECSService.LastDeployed).Hours() / 24)
				sb.WriteString(fmt.Sprintf("%-30s", fmt.Sprintf("%d days ago", daysAgo)))
			} else {
				sb.WriteString(fmt.Sprintf("%-30s", "N/A"))
			}
		}
		sb.WriteString("\n")

	case "taskdef":
		sb.WriteString(fmt.Sprintf("%-25s", "Field"))
		for _, env := range report.Environments {
			sb.WriteString(fmt.Sprintf("%-40s", env))
		}
		sb.WriteString("\n")
		sb.WriteString(strings.Repeat("─", 25+40*len(report.Environments)) + "\n")

		// CPU
		sb.WriteString(fmt.Sprintf("%-25s", "CPU"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.TaskDefinition != nil {
				sb.WriteString(fmt.Sprintf("%-40s", snap.TaskDefinition.CPU))
			} else {
				sb.WriteString(fmt.Sprintf("%-40s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Memory
		sb.WriteString(fmt.Sprintf("%-25s", "Memory"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.TaskDefinition != nil {
				sb.WriteString(fmt.Sprintf("%-40s", snap.TaskDefinition.Memory))
			} else {
				sb.WriteString(fmt.Sprintf("%-40s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Revision
		sb.WriteString(fmt.Sprintf("%-25s", "Revision"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.TaskDefinition != nil {
				sb.WriteString(fmt.Sprintf("%-40d", snap.TaskDefinition.Revision))
			} else {
				sb.WriteString(fmt.Sprintf("%-40s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Container Count
		sb.WriteString(fmt.Sprintf("%-25s", "Container Count"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.TaskDefinition != nil {
				sb.WriteString(fmt.Sprintf("%-40d", snap.TaskDefinition.ContainerCount))
			} else {
				sb.WriteString(fmt.Sprintf("%-40s", "N/A"))
			}
		}
		sb.WriteString("\n")

	case "network":
		sb.WriteString(fmt.Sprintf("%-25s", "Field"))
		for _, env := range report.Environments {
			sb.WriteString(fmt.Sprintf("%-40s", env))
		}
		sb.WriteString("\n")
		sb.WriteString(strings.Repeat("─", 25+40*len(report.Environments)) + "\n")

		// VPC ID
		sb.WriteString(fmt.Sprintf("%-25s", "VPC ID"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.Network != nil {
				sb.WriteString(fmt.Sprintf("%-40s", snap.Network.VPCID))
			} else {
				sb.WriteString(fmt.Sprintf("%-40s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Subnet Count
		sb.WriteString(fmt.Sprintf("%-25s", "Subnet Count"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.Network != nil {
				sb.WriteString(fmt.Sprintf("%-40d", len(snap.Network.Subnets)))
			} else {
				sb.WriteString(fmt.Sprintf("%-40s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Public IP Enabled
		sb.WriteString(fmt.Sprintf("%-25s", "Public IP Enabled"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.Network != nil {
				sb.WriteString(fmt.Sprintf("%-40s", formatBool(snap.Network.PublicIPEnabled)))
			} else {
				sb.WriteString(fmt.Sprintf("%-40s", "N/A"))
			}
		}
		sb.WriteString("\n")

	case "image":
		sb.WriteString(fmt.Sprintf("%-25s", "Field"))
		for _, env := range report.Environments {
			sb.WriteString(fmt.Sprintf("%-50s", env))
		}
		sb.WriteString("\n")
		sb.WriteString(strings.Repeat("─", 25+50*len(report.Environments)) + "\n")

		// Repository
		sb.WriteString(fmt.Sprintf("%-25s", "Repository"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.Image != nil {
				sb.WriteString(fmt.Sprintf("%-50s", snap.Image.Repository))
			} else {
				sb.WriteString(fmt.Sprintf("%-50s", "N/A"))
			}
		}
		sb.WriteString("\n")

		// Tag
		sb.WriteString(fmt.Sprintf("%-25s", "Tag"))
		for _, env := range report.Environments {
			if snap := report.Comparisons[env]; snap != nil && snap.Image != nil {
				tag := snap.Image.Tag
				if len(tag) > 45 {
					tag = tag[:42] + "..."
				}
				sb.WriteString(fmt.Sprintf("%-50s", tag))
			} else {
				sb.WriteString(fmt.Sprintf("%-50s", "N/A"))
			}
		}
		sb.WriteString("\n")
	}

	return sb.String()
}

// FormatHealthReportJSON formats a health report as JSON
func FormatHealthReportJSON(report *HealthReport) (string, error) {
	data, err := json.MarshalIndent(report, "", "  ")
	if err != nil {
		return "", err
	}
	return string(data), nil
}

// FormatComparisonReportJSON formats a comparison report as JSON
func FormatComparisonReportJSON(report *ComparisonReport) (string, error) {
	data, err := json.MarshalIndent(report, "", "  ")
	if err != nil {
		return "", err
	}
	return string(data), nil
}

func getStatusIcon(healthy bool) string {
	if healthy {
		return color.GreenString("✅")
	}
	return color.YellowString("⚠️ ")
}

func formatBool(b bool) string {
	if b {
		return "enabled"
	}
	return "disabled"
}

func extractTaskDefName(arn string) string {
	// Extract task definition name from ARN
	parts := strings.Split(arn, "/")
	if len(parts) > 0 {
		return parts[len(parts)-1]
	}
	return arn
}

func extractTaskID(arn string) string {
	// Extract task ID from ARN
	parts := strings.Split(arn, "/")
	if len(parts) > 0 {
		return parts[len(parts)-1]
	}
	return arn
}

// formatDifferenceSummary creates a summary of key differences between environments
func formatDifferenceSummary(report *ComparisonReport) string {
	var sb strings.Builder
	differences := []string{}

	if len(report.Environments) < 2 {
		return ""
	}

	// Compare running counts
	firstEnv := report.Environments[0]
	for i := 1; i < len(report.Environments); i++ {
		env := report.Environments[i]
		snap1 := report.Comparisons[firstEnv]
		snap2 := report.Comparisons[env]

		if snap1 != nil && snap2 != nil {
			// Running count differences
			if snap1.ECSService != nil && snap2.ECSService != nil {
				if snap1.ECSService.RunningCount != snap2.ECSService.RunningCount {
					differences = append(differences,
						fmt.Sprintf("Running tasks: %s=%d, %s=%d",
							firstEnv, snap1.ECSService.RunningCount,
							env, snap2.ECSService.RunningCount))
				}
			}

			// Image tag differences
			if snap1.Image != nil && snap2.Image != nil {
				if snap1.Image.Tag != snap2.Image.Tag {
					differences = append(differences,
						fmt.Sprintf("Image tags differ between %s and %s", firstEnv, env))
				}
			}

			// CPU/Memory differences
			if snap1.TaskDefinition != nil && snap2.TaskDefinition != nil {
				if snap1.TaskDefinition.CPU != snap2.TaskDefinition.CPU ||
					snap1.TaskDefinition.Memory != snap2.TaskDefinition.Memory {
					differences = append(differences,
						fmt.Sprintf("Task resources differ: %s (CPU:%s, Mem:%s) vs %s (CPU:%s, Mem:%s)",
							firstEnv, snap1.TaskDefinition.CPU, snap1.TaskDefinition.Memory,
							env, snap2.TaskDefinition.CPU, snap2.TaskDefinition.Memory))
				}
			}
		}
	}

	if len(differences) > 0 {
		sb.WriteString(color.YellowString("📊 KEY DIFFERENCES:\n"))
		for _, diff := range differences {
			sb.WriteString(color.YellowString("   • %s\n", diff))
		}
	} else {
		sb.WriteString(color.GreenString("✅ No significant differences detected\n"))
	}

	return sb.String()
}
