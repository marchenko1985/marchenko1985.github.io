# What happens when S3 callbacks finish signing documents out of order?

In the [Kafka experiment](../kafka-client-order/README.md) a worker could read one partition in order. I also wanted to see how far I could get on AWS with two S3 buckets, Lambda functions and object notifications. The buckets held the work. Looking at the keys showed which documents had reached each stage.

The nicest part of the prototype was using deletion as a signal. The most important limitation was that the first signed document available might be the second document submitted.

## Follow one request

For a request like `{"client":"a","number":2,"total":100}` the HTTP receiver generated the same key for both buckets.

```js
const num = data.number.toString().padStart(10, "0");
const key = `${data.client}/${num}.json`;
```

That gives `a/0000000002.json`. Fixed width makes lexicographic sorting useful within a client prefix. I'd validate a positive integer of at most ten digits and restrict the client identifier to a safe alphabet. Reusing a key for a different request would overwrite the previous object in an unversioned bucket.

| Trigger | Function | Action |
| --- | --- | --- |
| HTTP POST | Receiver | Write the request to the incoming bucket |
| Incoming object created | Signer | Read the request, sign it and write the same key in the signed bucket |
| Signed object created | Cleanup | Delete the corresponding incoming object |
| Incoming object deleted | Sender | Check the signed prefix, notify the external service and delete the signed object on success |

Why the extra cleanup function? The sender can run after the incoming object disappears because the signed copy should already exist. That assumption requires controlling who else can delete inputs. An administrative deletion can trigger the same event.

## Wire both incoming notifications together

The Terraform detail worth keeping is that one notification configuration owns both callbacks on the incoming bucket. These are abbreviated resource references.

```hcl
resource "aws_s3_bucket_notification" "incoming" {
  bucket = aws_s3_bucket.incoming.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.signer.arn
    events              = ["s3:ObjectCreated:*"]
  }
  lambda_function {
    lambda_function_arn = aws_lambda_function.sender.arn
    events              = ["s3:ObjectRemoved:Delete"]
  }

  depends_on = [aws_lambda_permission.signer, aws_lambda_permission.sender]
}
```

The signed bucket separately routes `s3:ObjectCreated:*` to cleanup. Grant S3 permission to invoke each function scoped to the source bucket and account before configuring notifications. The functions also need their own object permissions and the sender needs permission to list the signed prefix.

The demo assumed ordinary unversioned buckets. A delete marker in a versioned bucket has a distinct event type. I'd test the exact event before depending on it.

## What the first-key check actually proves

The sender used the equivalent of this JavaScript with the AWS SDK v2 interface.

```js
const prefix = key.split("/")[0] + "/";
const first = await s3.listObjectsV2({
  Bucket: signedBucket, Prefix: prefix, MaxKeys: 1
}).promise();

if (first.Contents?.[0]?.Key !== key) {
  throw new Error("This document is not first in the signed bucket");
}
```

In a general purpose bucket that finds the lowest **currently signed** number for the client. A simple counterexample is enough to break strict ordering.

1. Upload 1 and 2 for A. Delay the signer for 1.
2. The signer for 2 writes its result. Cleanup deletes incoming 2.
3. The sender lists the signed prefix. It sees only 2, passes the check and sends it.
4. The signer for 1 finishes.

Even a perfectly up-to-date listing gives the wrong business decision. The sender has no record of the next expected number. Two duplicate callbacks can also pass the same check before either deletes the signed object.

The opposite failure is easy to miss. If 1 and 2 are already signed, the callback for 2 may run first and refuse to send. Deleting signed 1 later doesn't trigger another incoming deletion for 2. Something must wake it up again.

## What I'd change before relying on it

- **Handle asynchronous failures correctly.** The original handlers caught errors and returned an HTTP-style `{statusCode: 500}`. For an asynchronous S3 invocation that's a successful return. Throw or reject to signal failure, configure a failure destination and arrange recovery for stranded work.
- **Treat callbacks as wake-ups.** Process the event records and decode S3 keys, including plus signs used for spaces. Expect duplicates and out-of-order events. S3 sequencers only help compare events for the same object key.
- **Track the next expected number per client.** For strict order I'd use a durable per-client cursor with conditional ownership. One worker claims the client, reads the exact expected key, calls the destination with a stable idempotency key, advances the cursor durably and then cleans up. Continue draining consecutive keys. A missing number needs a retry or explicit gap policy.
- **Test a crash after delivery.** If the external service accepted the request but the sender died before saving progress, replay must be safe. The remote service needs to recognize the same operation.

The cursor and recovery protocol are proposed changes. The prototype demonstrated the callback chain and first-key check. I'd reuse that chain for independent documents. Strict per-client delivery needs the additional state.

See [S3 event ordering and object keys](https://docs.aws.amazon.com/AmazonS3/latest/userguide/notification-content-structure.html) and [Lambda asynchronous failure handling](https://docs.aws.amazon.com/lambda/latest/dg/invocation-async-error-handling.html).
