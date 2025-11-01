# Import existing routes that were created outside of Terraform state
# These routes already exist in AWS but aren't tracked in the state file

# Import public internet gateway route
import {
  to = module.estuary_vpc.aws_route.public_internet_gateway
  id = "rtb-05d482b9dc0a9df18_0.0.0.0/0"
}

# Import private NAT gateway routes
import {
  to = module.estuary_vpc.aws_route.private_nat_gateway[0]
  id = "rtb-073ae00e07197bc0a_0.0.0.0/0"
}

import {
  to = module.estuary_vpc.aws_route.private_nat_gateway[1]
  id = "rtb-02045ccd51221ed0b_0.0.0.0/0"
}

import {
  to = module.estuary_vpc.aws_route.private_nat_gateway[2]
  id = "rtb-0d1294432e48c86d3_0.0.0.0/0"
}
