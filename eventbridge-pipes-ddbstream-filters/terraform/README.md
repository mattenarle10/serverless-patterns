# Filter Amazon DynamoDB Streams with Amazon EventBridge Pipes

Two Amazon EventBridge pipes read one Amazon DynamoDB stream. One accepts `INSERT` and emits `OrderCreated`. The other accepts `MODIFY` and emits `OrderUpdated`.

## Requirements

* AWS CLI credentials and a Region, plus permissions to deploy the example.
* Terraform, Git, and jq.

## Deployment Instructions

1. Clone the repository and open the variant.

   ```bash
   git clone https://github.com/aws-samples/serverless-patterns.git
   cd serverless-patterns/eventbridge-pipes-ddbstream-filters/terraform
   ```

2. Choose a unique name and deploy.

   ```bash
   export TF_VAR_name=pipes-ddb-filters-demo
   terraform init
   terraform apply
   ```

## How it works

Both pipes start at the beginning of the available stream and read one record per batch. They filter by `eventName` and send matching records to a custom event bus. The bus rule forwards events from `myapp.orders` to an observation queue for the walkthrough. The pipes use a separate dead-letter queue for failed deliveries.

## Testing

1. Wait until both pipes report `RUNNING`.

   ```bash
   terraform output -json pipe_names | jq -r '.[]' | while read -r pipe; do
     aws pipes describe-pipe --name "$pipe" --query CurrentState --output text
   done
   ```

2. Insert, update, and delete the same order.

   ```bash
   table=$(terraform output -raw table_name)
   key='{"id":{"S":"example-order"}}'
   aws dynamodb put-item --table-name "$table" \
     --item '{"id":{"S":"example-order"},"orderStatus":{"S":"NEW"}}'
   aws dynamodb update-item --table-name "$table" --key "$key" \
     --update-expression 'SET orderStatus = :status' \
     --expression-attribute-values '{":status":{"S":"PAID"}}' >/dev/null
   aws dynamodb delete-item --table-name "$table" --key "$key"
   ```

3. Poll the queue and match the event types to the stream operations. Repeat if the two events arrive in separate polls. Expect `OrderCreated INSERT` and `OrderUpdated MODIFY`. Verify that none of the received events contains `REMOVE`.

   ```bash
   queue=$(terraform output -raw observation_queue_url)
   aws sqs receive-message --queue-url "$queue" --wait-time-seconds 10 \
     --max-number-of-messages 10 --output json |
     jq -r '.Messages[]?.Body | fromjson | [."detail-type", .detail.eventName, .detail.dynamodb.Keys.id.S] | @tsv'
   ```

## Cleanup

Run `terraform destroy` with the same name and AWS Region.

----
Copyright Amazon.com, Inc. or its affiliates. All Rights Reserved.

SPDX-License-Identifier: MIT-0
