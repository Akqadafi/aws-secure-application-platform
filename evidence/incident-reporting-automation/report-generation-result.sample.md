# report-generation-result.sample.md

This is a repo-safe markdown version of the original `response.json`.

## Sample Report Generation Result

```json
{
  "ok": true,
  "incident_id": "project-YYYYMMDD-xxxxxx",
  "report_s3": "s3://example-incident-reports-bucket/reports/project-YYYYMMDD-xxxxxx.md"
}
```

## What this proves

- the report generation workflow completed successfully
- an incident report identifier was created
- the generated report was written to object storage

## Why this belongs in the repo

This is useful evidence for the **incident-reporting automation** part of the project because it shows the automation pipeline completed and produced a report artifact.
