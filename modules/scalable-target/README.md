# scalable-target

This module creates following resources.

- `aws_appautoscaling_target`
- `aws_appautoscaling_scheduled_action` (optional)

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.12 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.13 |
| <a name="requirement_telemetry"></a> [telemetry](#requirement\_telemetry) | >= 0.2.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.13 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_resource_group"></a> [resource\_group](#module\_resource\_group) | tedilabs/misc/aws//modules/resource-group | ~> 0.13.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_appautoscaling_scheduled_action.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_scheduled_action) | resource |
| [aws_appautoscaling_target.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_target) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_max_capacity"></a> [max\_capacity](#input\_max\_capacity) | (Required) The maximum capacity of the scalable target. Scaling policies do not scale out above this value. When the scalable target is registered or updated, Application Auto Scaling lowers the current capacity to this value if it is higher. | `number` | n/a | yes |
| <a name="input_min_capacity"></a> [min\_capacity](#input\_min\_capacity) | (Required) The minimum capacity of the scalable target. Scaling policies do not scale in below this value. When the scalable target is registered or updated, Application Auto Scaling raises the current capacity to this value if it is lower. | `number` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | (Required) A name to identify the scalable target. Used for the `Name` tag of the scalable target and the name of the resource group. It does not need to be unique and is not sent to Application Auto Scaling. | `string` | n/a | yes |
| <a name="input_resource_id"></a> [resource\_id](#input\_resource\_id) | (Required) The identifier of the resource associated with the scalable target. The format depends on the service. For example, `service/{cluster-name}/{service-name}` for an ECS service, `table/{table-name}` for a DynamoDB table, `cluster:{cluster-name}` for an Aurora DB cluster, `function:{function-name}:{alias}` for a Lambda alias, and the cluster ARN for an MSK cluster. | `string` | n/a | yes |
| <a name="input_scalable_dimension"></a> [scalable\_dimension](#input\_scalable\_dimension) | (Required) The scalable dimension of the scalable target, in the format `{service-namespace}:{resource-type}:{property}`. For example, `ecs:service:DesiredCount`, `dynamodb:table:ReadCapacityUnits`, `rds:cluster:ReadReplicaCount`, `lambda:function:ProvisionedConcurrency` and `kafka:broker-storage:VolumeSize`. | `string` | n/a | yes |
| <a name="input_service_namespace"></a> [service\_namespace](#input\_service\_namespace) | (Required) The namespace of the AWS service that provides the resource. Valid values are `appstream`, `cassandra`, `comprehend`, `custom-resource`, `dynamodb`, `ec2`, `ecs`, `elasticache`, `elasticmapreduce`, `kafka`, `lambda`, `neptune`, `rds`, `sagemaker`, `workspaces`. | `string` | n/a | yes |
| <a name="input_module_tags_enabled"></a> [module\_tags\_enabled](#input\_module\_tags\_enabled) | (Optional) Whether to create AWS Resource Tags for the module information. | `bool` | `true` | no |
| <a name="input_region"></a> [region](#input\_region) | (Optional) The region in which to create the module resources. If not provided, the module resources will be created in the provider's configured region. | `string` | `null` | no |
| <a name="input_resource_group"></a> [resource\_group](#input\_resource\_group) | (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.<br/>    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.<br/>    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.<br/>    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`. | <pre>object({<br/>    enabled     = optional(bool, true)<br/>    name        = optional(string, "")<br/>    description = optional(string, "Managed by Terraform.")<br/>  })</pre> | `{}` | no |
| <a name="input_role_arn"></a> [role\_arn](#input\_role\_arn) | (Optional) The ARN of the IAM role that allows Application Auto Scaling to modify the scalable target on your behalf. Required only for services that do not support service-linked roles, such as Amazon EMR. If not provided, Application Auto Scaling uses the service-linked role for the service and creates it if it does not exist. | `string` | `null` | no |
| <a name="input_scheduled_actions"></a> [scheduled\_actions](#input\_scheduled\_actions) | (Optional) A list of scheduled actions for the scalable target. A scheduled action changes `min_capacity` and `max_capacity` of the scalable target at the scheduled time, and scaling policies keep working within the new range. Terraform reverts the range changed by a scheduled action to `min_capacity` and `max_capacity` of this module on the next apply. Each item of `scheduled_actions` as defined below.<br/>    (Required) `name` - The name of the scheduled action. Must be unique in `scheduled_actions`.<br/>    (Required) `schedule` - The schedule of the action. Supports `at(yyyy-mm-ddThh:mm:ss)` for a one-time action, `rate(value unit)` and `cron(fields)` for a recurring action.<br/>    (Optional) `timezone` - The time zone of `at()` and `cron()` expressions in `schedule`, such as `Asia/Seoul`. Cannot be set with `start_time` or `end_time`. If not provided, `UTC` is used.<br/>    (Optional) `start_time` - The date and time to start the recurring schedule, in RFC 3339 format such as `2026-01-01T00:00:00Z` or `2026-01-01T09:00:00+09:00`. Cannot be set with `timezone`.<br/>    (Optional) `end_time` - The date and time to end the recurring schedule, in RFC 3339 format such as `2026-01-01T00:00:00Z` or `2026-01-01T09:00:00+09:00`. Cannot be set with `timezone`.<br/>    (Optional) `min_capacity` - The minimum capacity to set at the scheduled time. At least one of `min_capacity` or `max_capacity` is required.<br/>    (Optional) `max_capacity` - The maximum capacity to set at the scheduled time. At least one of `min_capacity` or `max_capacity` is required. | <pre>list(object({<br/>    name         = string<br/>    schedule     = string<br/>    timezone     = optional(string)<br/>    start_time   = optional(string)<br/>    end_time     = optional(string)<br/>    min_capacity = optional(number)<br/>    max_capacity = optional(number)<br/>  }))</pre> | `[]` | no |
| <a name="input_suspension"></a> [suspension](#input\_suspension) | (Optional) The configuration to suspend the scaling activities of the scalable target. Use it to stop scaling temporarily, for example during a deployment or an incident. `suspension` as defined below.<br/>    (Optional) `scale_in` - Whether to suspend the scale-in activities triggered by scaling policies. Defaults to `false`.<br/>    (Optional) `scale_out` - Whether to suspend the scale-out activities triggered by scaling policies. Defaults to `false`.<br/>    (Optional) `scheduled_scaling` - Whether to suspend the scaling activities of scheduled actions. Defaults to `false`. | <pre>object({<br/>    scale_in          = optional(bool, false)<br/>    scale_out         = optional(bool, false)<br/>    scheduled_scaling = optional(bool, false)<br/>  })</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to add to all resources. | `map(string)` | `{}` | no |
| <a name="input_telemetry"></a> [telemetry](#input\_telemetry) | (Optional) A configuration to collect telemetry data for the module. This is used to improve the module and its features. To send pseudonyms instead of identifying values such as the hostname and the Git remote, set `pseudonymization_enabled` to `true`. Pseudonyms are not anonymous; to keep data from being sent, disable its collector. The default configuration enables telemetry collection for machine, network, git, github, github actions, HCP Terraform, terraform, and toolchain. You can disable telemetry collection by setting `enabled` to `false`. `telemetry` block as defined below.<br/>    (Optional) `enabled` - Whether to enable telemetry collection. Default is `true`.<br/>    (Optional) `capture_machine` - Whether to capture machine information. Default is `true`.<br/>    (Optional) `capture_network` - Whether to capture network information. Default is `true`.<br/>    (Optional) `capture_git` - Whether to capture git information. Default is `true`.<br/>    (Optional) `capture_github` - Whether to capture GitHub information. Default is `true`.<br/>    (Optional) `capture_github_actions` - Whether to capture GitHub Actions information. Default is `true`.<br/>    (Optional) `capture_hcp_terraform` - Whether to capture HCP Terraform information. Default is `true`.<br/>    (Optional) `capture_terraform` - Whether to capture Terraform information. Default is `true`.<br/>    (Optional) `capture_toolchain` - Whether to capture toolchain information. Default is `true`.<br/>    (Optional) `pseudonymization_enabled` - Whether to enable pseudonymization of the captured data. Default is `false`. | <pre>object({<br/>    enabled = optional(bool, true)<br/><br/>    capture_machine        = optional(bool, true)<br/>    capture_network        = optional(bool, true)<br/>    capture_git            = optional(bool, true)<br/>    capture_github         = optional(bool, true)<br/>    capture_github_actions = optional(bool, true)<br/>    capture_hcp_terraform  = optional(bool, true)<br/>    capture_terraform      = optional(bool, true)<br/>    capture_toolchain      = optional(bool, true)<br/><br/>    pseudonymization_enabled = optional(bool, false)<br/>  })</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the scalable target. |
| <a name="output_id"></a> [id](#output\_id) | The ID of the scalable target. |
| <a name="output_max_capacity"></a> [max\_capacity](#output\_max\_capacity) | The maximum capacity of the scalable target. |
| <a name="output_min_capacity"></a> [min\_capacity](#output\_min\_capacity) | The minimum capacity of the scalable target. |
| <a name="output_name"></a> [name](#output\_name) | The name to identify the scalable target. |
| <a name="output_region"></a> [region](#output\_region) | The AWS region this module resources resides in. |
| <a name="output_resource_group"></a> [resource\_group](#output\_resource\_group) | The resource group created to manage resources in this module. |
| <a name="output_resource_id"></a> [resource\_id](#output\_resource\_id) | The identifier of the resource associated with the scalable target. |
| <a name="output_role_arn"></a> [role\_arn](#output\_role\_arn) | The ARN of the IAM role that allows Application Auto Scaling to modify the scalable target. |
| <a name="output_scalable_dimension"></a> [scalable\_dimension](#output\_scalable\_dimension) | The scalable dimension of the scalable target. |
| <a name="output_scheduled_actions"></a> [scheduled\_actions](#output\_scheduled\_actions) | A map of the scheduled actions for the scalable target. Each key is the name of the scheduled action. |
| <a name="output_service_namespace"></a> [service\_namespace](#output\_service\_namespace) | The namespace of the AWS service that provides the resource. |
| <a name="output_suspension"></a> [suspension](#output\_suspension) | The configuration to suspend the scaling activities of the scalable target. |
<!-- END_TF_DOCS -->
