# Copyright Amazon.com, Inc. or its affiliates. All Rights Reserved.
# SPDX-License-Identifier: MIT-0

mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam:::role/pipes-fixture" }
  }

  mock_resource "aws_dynamodb_table" {
    defaults = { stream_arn = "arn:aws:dynamodb:::table/orders/stream/fixture" }
  }

  mock_resource "aws_cloudwatch_event_bus" {
    defaults = { arn = "arn:aws:events:::event-bus/orders" }
  }

  mock_resource "aws_sqs_queue" {
    defaults = { arn = "arn:aws:sqs:::fixture" }
  }
}

run "route_insert_and_modify_separately" {
  assert {
    condition = (
      jsondecode(one(one(one(aws_pipes_pipe.orders["created"].source_parameters).filter_criteria).filter).pattern).eventName[0] == "INSERT" &&
      jsondecode(one(one(one(aws_pipes_pipe.orders["updated"].source_parameters).filter_criteria).filter).pattern).eventName[0] == "MODIFY" &&
      one(one(aws_pipes_pipe.orders["created"].target_parameters).eventbridge_event_bus_parameters).detail_type == "OrderCreated" &&
      one(one(aws_pipes_pipe.orders["updated"].target_parameters).eventbridge_event_bus_parameters).detail_type == "OrderUpdated"
    )
    error_message = "The insert and modify filters must emit separate event types on the bus."
  }

  assert {
    condition = alltrue([
      for pipe in aws_pipes_pipe.orders :
      pipe.source == aws_dynamodb_table.orders.stream_arn && pipe.target == aws_cloudwatch_event_bus.orders.arn
    ])
    error_message = "Both pipes must use the same DynamoDB stream and event bus."
  }
}
