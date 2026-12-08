mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::000000000000:role/example-sse-dashboard" }
  }

  mock_resource "aws_lambdaweb_function" {
    defaults = { arn = "arn:aws:lambda:ap-northeast-1:000000000000:web-function/web-sse-test" }
  }

  mock_resource "aws_s3_object" {
    defaults = { version_id = "fixture-version" }
  }
}

variables {
  aws_region = "ap-northeast-1"
  name       = "web-sse-test"
}

run "keeps_the_browser_stream_open" {
  assert {
    condition = (
      aws_lambdaweb_function_endpoint.app.auth_type == "ApplicationManaged" &&
      aws_lambdaweb_function_endpoint.app.endpoint_type == "HomeRegion" &&
      aws_lambdaweb_function_endpoint.app.auto_deployment_mode == "LatestRevision" &&
      one(aws_lambdaweb_function_revision.app.service_config).timeout_seconds == 900
    )
    error_message = "The dashboard needs a public regional endpoint and the sample's 900-second request timeout."
  }

  assert {
    condition = (
      one(aws_s3_bucket_versioning.code.versioning_configuration).status == "Enabled" &&
      one(one(one(aws_lambdaweb_function_revision.app.build_config).code_config).s3_object).version_id == aws_s3_object.package.version_id &&
      jsondecode(aws_s3_bucket_policy.code.policy).Statement[0].Condition.ArnLike["aws:SourceArn"] == "${aws_lambdaweb_function.app.arn}/revision/*"
    )
    error_message = "The revision must pin the versioned package, and only this function's revisions should get Lambda service access to it."
  }
}
