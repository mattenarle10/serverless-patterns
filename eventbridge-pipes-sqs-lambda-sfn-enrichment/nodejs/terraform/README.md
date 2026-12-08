# Amazon SQS to AWS Lambda with AWS Step Functions enrichment

An Amazon EventBridge pipe reads Amazon SQS messages, looks up orders in Amazon DynamoDB through an AWS Step Functions Express workflow, and sends matches to AWS Lambda.

## Requirements

* AWS CLI credentials and a Region, plus permissions to deploy the example.
* Terraform and Git.

## Deployment Instructions

1. Clone the repository and open the variant.

   ```bash
   git clone https://github.com/aws-samples/serverless-patterns.git
   cd serverless-patterns/eventbridge-pipes-sqs-lambda-sfn-enrichment/nodejs/terraform
   ```

2. Choose a unique name and deploy.

   ```bash
   export TF_VAR_name=pipes-sqs-enrichment-demo
   terraform init
   terraform apply
   ```

## How it works

The pipe reads one SQS message per batch. The Express workflow parses the message body, looks up its `order_id`, and returns a one-element array for a matching order. A missing order returns an empty array, which skips the Lambda target. The Node.js handler logs the enriched order ID and status. Amazon SQS can redrive messages that repeatedly fail processing to the dead-letter queue.

## Testing

1. Wait for the pipe to report `RUNNING`. Seed the order table.

   ```bash
   aws pipes describe-pipe --name "$(terraform output -raw pipe_name)" \
     --query CurrentState --output text
   table=$(terraform output -raw table_name)
   aws dynamodb put-item --table-name "$table" \
     --item '{"Id":{"S":"demo-order"},"Status":{"S":"PAID"}}'
   ```

2. Send the order ID over SQS and check the Lambda logs for `"orderId":"demo-order"` and `"orderStatus":"PAID"`. Repeat the log read if delivery takes a few seconds.

   ```bash
   aws sqs send-message --queue-url "$(terraform output -raw queue_url)" \
     --message-body '{"order_id":"demo-order"}'
   aws logs tail "$(terraform output -raw log_group_name)" --since 5m
   ```

3. Verify that looking up an absent order returns `[]`.

   ```bash
   aws stepfunctions start-sync-execution --state-machine-arn "$(terraform output -raw state_machine_arn)" \
     --input '[{"body":"{\"order_id\":\"missing-order\"}"}]' --query '[status,output]' --output json
   ```

## Cleanup

Run `terraform destroy` with the same name and AWS Region.

----
Copyright Amazon.com, Inc. or its affiliates. All Rights Reserved.

SPDX-License-Identifier: MIT-0
