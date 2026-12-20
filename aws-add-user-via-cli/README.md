# Inspect the IAM policies behind an S3 read-only user

My original AWS CLI example created an IAM user and attached `AmazonS3ReadOnlyAccess`. That AWS-managed policy can grant reads across many buckets. A second example mixed in Lambda and CloudWatch permissions that were unnecessary for S3 reads. To review an existing user start with direct policy attachments.

```bash
aws iam list-attached-user-policies --user-name example-reader
aws iam list-user-policies --user-name example-reader
aws iam list-groups-for-user --user-name example-reader
```

These lists alone do not establish effective access. For a single bucket scope `s3:ListBucket` to the bucket ARN and `s3:GetObject` to the required objects. For people prefer federated access with temporary credentials. [IAM user documentation](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_users_create.html)
