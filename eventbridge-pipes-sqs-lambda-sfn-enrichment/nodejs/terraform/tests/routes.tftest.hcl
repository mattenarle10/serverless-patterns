# Copyright Amazon.com, Inc. or its affiliates. All Rights Reserved.
# SPDX-License-Identifier: MIT-0

mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam:::role/pipes-fixture" }
  }

  mock_resource "aws_sqs_queue" {
    defaults = { arn = "arn:aws:sqs:::fixture" }
  }

  mock_resource "aws_sfn_state_machine" {
    defaults = { arn = "arn:aws:states:::stateMachine:lookup" }
  }

  mock_resource "aws_lambda_function" {
    defaults = { arn = "arn:aws:lambda:::function:target" }
  }
}

run "lookup_before_invoking_target" {
  assert {
    condition = (
      aws_pipes_pipe.orders.source == aws_sqs_queue.orders.arn &&
      aws_pipes_pipe.orders.enrichment == aws_sfn_state_machine.enrichment.arn &&
      aws_pipes_pipe.orders.target == aws_lambda_function.target.arn &&
      aws_sfn_state_machine.enrichment.type == "EXPRESS" &&
      one(one(aws_pipes_pipe.orders.source_parameters).sqs_queue_parameters).batch_size == 1
    )
    error_message = "The pipe must look up each single-message batch in the Express workflow before invoking Lambda."
  }

  assert {
    condition = (
      jsondecode(aws_sfn_state_machine.enrichment.definition).States["Look up order"].Parameters.TableName == aws_dynamodb_table.orders.name &&
      length(jsondecode(aws_sfn_state_machine.enrichment.definition).States["Skip target"].Result) == 0 &&
      aws_sqs_queue.orders.visibility_timeout_seconds >= 6 * (
        jsondecode(aws_sfn_state_machine.enrichment.definition).TimeoutSeconds + aws_lambda_function.target.timeout
      )
    )
    error_message = "The workflow must use the example table, suppress unmatched orders, and fit within the queue visibility timeout."
  }
}
