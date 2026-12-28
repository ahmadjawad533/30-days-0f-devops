# Day 16 Cost and Cleanup Checklist

References:
- S3 Pricing: https://aws.amazon.com/s3/pricing/

- [ ] Read S3 storage, request, and data transfer pricing before running.
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Confirm all object versions, delete markers, and incomplete multipart uploads are removed before deleting the bucket.
- [ ] Verify `outputs/07-cleanup-verify.txt` reports `none remaining`.
- [ ] Check AWS Billing the next day.
