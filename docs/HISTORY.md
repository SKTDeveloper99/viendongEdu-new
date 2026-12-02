# History

Closed reports, old release notes and finished migration maps are not kept in
the checkout. They live in Git under the tag `docs-history-2026-12-02`:

```
git show docs-history-2026-12-02:docs/<file>
git ls-tree --name-only docs-history-2026-12-02 docs/
```

Retired files: NIGHT_JOB_07_REPORT.md, ONLINE_FIRST_API_AUDIT_2026-09-29.md,
UNIFIED_APP_READINESS_2026-09-29.md, release-6.0.8-2.md, release-6.0.9-1.md,
release-6.0.9-2.md, kich-ban-thu-5-phut.md, and the three ims_to_crm_*_map.md
files (the IMS-to-CRM migration is done; the files they name are gone).

Living docs: ARCHITECTURE.md, CRASHLYTICS.md, weekend-release-checklist.md,
infinite/.
