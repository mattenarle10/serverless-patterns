# Copyright Amazon.com, Inc. or its affiliates. All Rights Reserved.
# SPDX-License-Identifier: MIT-0

mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam:::role/websocket-integration" }
  }
}

run "tracks_connections" {
  assert {
    condition = (
      endswith(aws_apigatewayv2_integration.lifecycle["$connect"].integration_uri, ":dynamodb:action/PutItem") &&
      endswith(aws_apigatewayv2_integration.lifecycle["$disconnect"].integration_uri, ":dynamodb:action/DeleteItem") &&
      alltrue([
        for key, route in aws_apigatewayv2_route.lifecycle :
        route.target == "integrations/${aws_apigatewayv2_integration.lifecycle[key].id}"
      ])
    )
    error_message = "Each lifecycle route must use its corresponding direct DynamoDB integration."
  }

  assert {
    condition = (
      aws_dynamodb_table.connections.hash_key == "connectionid" &&
      one(aws_dynamodb_table.connections.ttl).enabled &&
      one(aws_dynamodb_table.connections.ttl).attribute_name == "ttl" &&
      jsondecode(aws_iam_role_policy.connections.policy).Statement[0].Resource == aws_dynamodb_table.connections.arn &&
      toset(jsondecode(aws_iam_role_policy.connections.policy).Statement[0].Action) == toset(["dynamodb:PutItem", "dynamodb:DeleteItem"])
    )
    error_message = "The table must expire stale connections, and the role must be limited to writing items in that table."
  }
}
