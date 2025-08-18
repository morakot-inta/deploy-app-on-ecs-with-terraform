locals {
  project_name = "api02"
  region       = "ap-southeast-1"

  vpc_name = "vpc-${local.project_name}"

  # alb
  alb_name = "alb-${local.project_name}"

  # service
  service1_name = "nginx-${local.project_name}"
  service1_container_port = 80

  # ecs cluster
  ecs_cluster_name = "ecs-cluster-${local.project_name}"
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.0.1"

  name = local.vpc_name
  cidr = "10.0.0.0/16"

  azs                 = ["ap-southeast-1a", "ap-southeast-1b"]
  public_subnets      = ["10.0.2.0/24", "10.0.3.0/24"]
  private_subnets     = ["10.0.0.0/24", "10.0.1.0/24"]
  elasticache_subnets = ["10.0.4.0/24", "10.0.5.0/24"]
  database_subnets    = ["10.0.6.0/24", "10.0.7.0/24"]

  enable_nat_gateway = true
  single_nat_gateway = true
}

module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "9.17.0"

  name     = local.alb_name
  internal = false

  vpc_id  = module.vpc.vpc_id
  subnets = module.vpc.public_subnets
  enable_deletion_protection = false

  security_group_ingress_rules = {
    all_http = {
      from_port   = 80
      to_port     = 80
      ip_protocol = "tcp"
      description = "HTTP web traffic"
      cidr_ipv4   = "0.0.0.0/0"
    }
  }
  security_group_egress_rules = {
    all = {
      ip_protocol = "-1"
      cidr_ipv4   = "10.0.0.0/16"
    }
  }

  listeners = {
    http = {
      port     = 80
      protocol = "HTTP"

      rules = {
        (local.service1_name) = {
          priority = 100
          actions = [
            {
              type             = "forward"
              target_group_key = local.service1_name
            }
          ]
          conditions = [{
            host_header = {
              values = ["${local.service1_name}.example.com"]
            }
          }]
        }
      }

      fixed_response = {
        content_type = "text/plain"
        message_body = "alb-02 Service is unavailable"
        status_code  = "503"
      }
    }
    
  }

  ################################################################################
  # Target Group(s)
  ################################################################################
  target_groups = {
    (local.service1_name) = {
      name                      = "${local.service1_name}-tg"
      backend_protocol          = "HTTP"
      backend_port              = local.service1_container_port 
      target_type               = "ip"
      load_balancing_cross_zone = true
      create_attachment         = false
    }
  }

  depends_on = [ module.vpc ]
}

module "ecs_cluster" {
  source  = "terraform-aws-modules/ecs/aws//modules/cluster"
  version = "6.2.2"

  name = local.ecs_cluster_name

  configuration = {
    execute_command_configuration = {
      logging = "OVERRIDE"
      log_configuration = {
        cloud_watch_log_group_name = "/aws/ecs/aws-ecs-cluster"
      }
    }
  }

  default_capacity_provider_strategy = {
    FARGATE = {
    }
  }
}

################################################################################
# Supporting Resources
################################################################################
resource "aws_service_discovery_http_namespace" "this" {
  name        = local.project_name
  description = "CloudMap namespace for ${local.project_name}"
}

################################################################################
# Service 1
################################################################################
module "ecs_service1" {
  source  = "terraform-aws-modules/ecs/aws//modules/service"
  version = "6.2.2"

  name        = local.service1_name
  cluster_arn = module.ecs_cluster.arn

  cpu    = 256
  memory = 512

  container_definitions = {
    (local.service1_name) = {
      cpu       = 256
      memory    = 512
      essential = true
      image     = "nginx:latest"
      portMappings = [
        {
          name = local.service1_name
          containerPort = local.service1_container_port
          hostPort = local.service1_container_port
          protocol       = "tcp"
        }
      ]
      readonlyRootFilesystem    = false
      enable_cloudwatch_logging = true
      cloudwatch_log_group_retention_in_days = 7

    }
  }

  service_connect_configuration = {
    namespace = local.project_name
    service = [{
      client_alias = {
        port     = local.service1_container_port
        dns_name = local.service1_name
      }
      port_name      = local.service1_name 
      discovery_name = local.service1_name
    }]
  }

  load_balancer = {
    service = {
      target_group_arn = module.alb.target_groups[local.service1_name].arn
      container_name   = local.service1_name
      container_port   = local.service1_container_port 
    }
  }

  subnet_ids = module.vpc.private_subnets
  security_group_ingress_rules = {
    alb_3000 = {
      description                  = "Service port"
      from_port                    = local.service1_container_port
      ip_protocol                  = "tcp"
      referenced_security_group_id = module.alb.security_group_id
    }
  }
  security_group_egress_rules = {
    all = {
      ip_protocol = "-1"
      cidr_ipv4   = "0.0.0.0/0"
    }
  }

}
