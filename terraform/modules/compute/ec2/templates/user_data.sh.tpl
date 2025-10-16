#!/bin/bash
# ==============================================================================
# EC2 User Data Script - JMeter Installation and Configuration
# ==============================================================================
# This script runs on first boot to set up the EC2 instance with JMeter
# and necessary dependencies for PostgreSQL load testing

set -e

# Logging
exec > >(tee /var/log/user-data.log)
exec 2>&1

echo "=========================================="
echo "Starting JMeter EC2 Setup"
echo "=========================================="
echo "Project: ${project_name}"
echo "Environment: ${environment}"
echo "Timestamp: $(date)"

# Update system packages
echo "Updating system packages..."
dnf update -y

# Install required packages
echo "Installing required packages..."
dnf install -y \
    java-11-amazon-corretto \
    wget \
    unzip \
    htop \
    postgresql15 \
    postgresql15-contrib \
    vim

# Set Java home
export JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto
echo "export JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto" >> /etc/profile.d/java.sh
echo 'export PATH=$JAVA_HOME/bin:$PATH' >> /etc/profile.d/java.sh

# Install JMeter
JMETER_VERSION="5.6.3"
echo "Installing Apache JMeter $${JMETER_VERSION}..."
cd /opt
wget https://archive.apache.org/dist/jmeter/binaries/apache-jmeter-$${JMETER_VERSION}.tgz
tar -xzf apache-jmeter-$${JMETER_VERSION}.tgz
ln -s apache-jmeter-$${JMETER_VERSION} jmeter
rm apache-jmeter-$${JMETER_VERSION}.tgz

# Download PostgreSQL JDBC driver
echo "Downloading PostgreSQL JDBC driver..."
cd /opt/jmeter/lib
wget https://jdbc.postgresql.org/download/postgresql-42.7.4.jar

# Create JMeter bin symlinks
ln -sf /opt/jmeter/bin/jmeter /usr/local/bin/jmeter
ln -sf /opt/jmeter/bin/jmeter-server /usr/local/bin/jmeter-server

# Set permissions
chown -R ec2-user:ec2-user /opt/jmeter
chmod +x /opt/jmeter/bin/*.sh

# Create working directory for test scripts
mkdir -p /home/ec2-user/jmeter-tests
chown ec2-user:ec2-user /home/ec2-user/jmeter-tests

# Create database connection info file
cat > /home/ec2-user/jmeter-tests/db_connection.properties << EOF
# Database Connection Properties
jdbc.driver=org.postgresql.Driver
jdbc.url=jdbc:postgresql://${rds_endpoint}:${rds_port}/${rds_database}
jdbc.username=${rds_username}
# Note: Password should be set separately for security
# jdbc.password=YOUR_PASSWORD_HERE

# Connection Pool Settings
jdbc.pool.max_connections=50
jdbc.pool.timeout=30000
EOF

# Create sample JMeter test plan
cat > /home/ec2-user/jmeter-tests/sample_db_test.jmx << 'JMXEOF'
<?xml version="1.0" encoding="UTF-8"?>
<jmeterTestPlan version="1.2" properties="5.0" jmeter="5.6.3">
  <hashTree>
    <TestPlan guiclass="TestPlanGui" testclass="TestPlan" testname="PostgreSQL Load Test" enabled="true">
      <stringProp name="TestPlan.comments">Sample PostgreSQL load test</stringProp>
      <boolProp name="TestPlan.functional_mode">false</boolProp>
      <boolProp name="TestPlan.serialize_threadgroups">false</boolProp>
      <elementProp name="TestPlan.user_defined_variables" elementType="Arguments" guiclass="ArgumentsPanel" testclass="Arguments" testname="User Defined Variables" enabled="true">
        <collectionProp name="Arguments.arguments"/>
      </elementProp>
      <stringProp name="TestPlan.user_define_classpath"></stringProp>
    </TestPlan>
    <hashTree>
      <ThreadGroup guiclass="ThreadGroupGui" testclass="ThreadGroup" testname="Database Users" enabled="true">
        <stringProp name="ThreadGroup.on_sample_error">continue</stringProp>
        <elementProp name="ThreadGroup.main_controller" elementType="LoopController" guiclass="LoopControlPanel" testclass="LoopController" testname="Loop Controller" enabled="true">
          <boolProp name="LoopController.continue_forever">false</boolProp>
          <stringProp name="LoopController.loops">10</stringProp>
        </elementProp>
        <stringProp name="ThreadGroup.num_threads">5</stringProp>
        <stringProp name="ThreadGroup.ramp_time">10</stringProp>
        <longProp name="ThreadGroup.start_time">1</longProp>
        <longProp name="ThreadGroup.end_time">1</longProp>
        <boolProp name="ThreadGroup.scheduler">false</boolProp>
        <stringProp name="ThreadGroup.duration"></stringProp>
        <stringProp name="ThreadGroup.delay"></stringProp>
      </ThreadGroup>
      <hashTree>
        <JDBCSampler guiclass="TestBeanGUI" testclass="JDBCSampler" testname="Simple Query" enabled="true">
          <stringProp name="dataSource">postgres</stringProp>
          <stringProp name="query">SELECT version();</stringProp>
          <stringProp name="queryType">Select Statement</stringProp>
          <stringProp name="queryTimeout"></stringProp>
          <stringProp name="resultSetHandler">Store as String</stringProp>
          <stringProp name="resultVariable"></stringProp>
          <stringProp name="variableNames"></stringProp>
        </JDBCSampler>
        <hashTree/>
      </hashTree>
    </hashTree>
  </hashTree>
</jmeterTestPlan>
JMXEOF

# Create README with instructions
cat > /home/ec2-user/jmeter-tests/README.md << 'READMEEOF'
# JMeter Load Testing Setup

## Quick Start

### 1. Set Database Password
Edit the connection properties file:
```bash
vi ~/jmeter-tests/db_connection.properties
```

### 2. Test Database Connection
```bash
psql -h ${rds_endpoint} -p ${rds_port} -U ${rds_username} -d ${rds_database}
```

### 3. Run JMeter GUI Mode (for test development)
```bash
jmeter
```

### 4. Run JMeter in CLI Mode (for load testing)
```bash
jmeter -n -t ~/jmeter-tests/sample_db_test.jmx -l results.jtl
```

### 5. Run JMeter with Custom Properties
```bash
jmeter -n -t ~/jmeter-tests/sample_db_test.jmx \
  -l results.jtl \
  -j jmeter.log \
  -e -o report/
```

## JMeter Locations
- Installation: /opt/jmeter
- Binary: /usr/local/bin/jmeter
- JDBC Driver: /opt/jmeter/lib/postgresql-42.7.4.jar
- Test Scripts: ~/jmeter-tests/

## Database Connection Info
- Host: ${rds_endpoint}
- Port: ${rds_port}
- Database: ${rds_database}
- Username: ${rds_username}

## Useful Commands

### Check JMeter version
```bash
jmeter --version
```

### Test JDBC connection
```bash
java -cp /opt/jmeter/lib/postgresql-42.7.4.jar:/opt/jmeter/lib/ext/* \
  org.postgresql.Driver \
  jdbc:postgresql://${rds_endpoint}:${rds_port}/${rds_database} \
  ${rds_username} YOUR_PASSWORD
```

### Monitor system resources
```bash
htop
```

### View CloudWatch logs
```bash
tail -f /var/log/user-data.log
```
READMEEOF

# Set ownership for all created files
chown -R ec2-user:ec2-user /home/ec2-user/jmeter-tests

# Create completion marker
echo "JMeter installation completed successfully on $(date)" > /opt/jmeter/.install_complete

echo "=========================================="
echo "JMeter EC2 Setup Complete"
echo "=========================================="
echo "JMeter version: $${JMETER_VERSION}"
echo "PostgreSQL JDBC driver installed"
echo "Test scripts location: /home/ec2-user/jmeter-tests"
echo "View README: cat /home/ec2-user/jmeter-tests/README.md"
