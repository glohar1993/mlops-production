# Grafana + Splunk Dashboard Template Guide
**Ticket:** CLR-3973 | **Research:** CLR-3774

---

## Overview

This guide covers everything you need to fork and customize the `splunk-dashboard-template.json` for your team. The template connects Grafana directly to Splunk as a data source, using SPL (Splunk Processing Language) queries for all panels.

---

## 1. Prerequisites

| Requirement | Details |
|---|---|
| Grafana | v10.0+ (schemaVersion 38) |
| Splunk Plugin | `grafana-splunk-datasource` v3.0+ — install via **Grafana → Plugins → Search "Splunk"** |
| Splunk access | A Splunk instance with your index accessible, plus an API token |

---

## 2. Connect Grafana to Your Splunk Instance

1. In Grafana, go to **Settings → Data Sources → Add data source**
2. Search for **"Splunk"** and select `grafana-splunk-datasource`
3. Fill in:
   - **Host:** `https://<your-splunk-host>` (e.g., `https://splunk.example.com`)
   - **Port:** `8089` (default Splunk API port)
   - **Token:** Your Splunk HEC or REST API token
   - **Skip TLS Verify:** toggle on for internal/self-signed certs
4. Click **Save & Test** — you should see "Data source is working"
5. Note the data source **name** you gave it (e.g., `Splunk-Prod`) — you will select this when importing the template

---

## 3. How to Fork (Duplicate) the Template

### Option A — Import JSON directly
1. In Grafana, go to **Dashboards → Import**
2. Click **Upload JSON file** and select `splunk-dashboard-template.json`
3. In the import dialog, map **DS_SPLUNK** to your configured Splunk data source
4. Give your fork a new name (e.g., `[TeamName] Business Metrics`)
5. Click **Import**

### Option B — Duplicate in Grafana UI
1. Open the imported template dashboard
2. Click the **gear icon (Dashboard Settings) → Save As**
3. Name your copy and save to your team's folder

> After forking, the original template remains untouched. All changes stay in your copy.

---

## 4. Configure Template Variables (Top of Dashboard)

The template exposes three variables via the dropdown at the top:

| Variable | Default | What to change |
|---|---|---|
| `splunk_index` | `cfs_bpcs_gala_100740` | Replace with your team's Splunk index |
| `sourcetype` | `cfs_bpcs_ccar_hec_st` | Replace with your sourcetype |
| `time_range` | `1h` | Bucket granularity for time-series aggregation |

To edit variables: **Dashboard Settings → Variables → click the variable name**.

---

## 5. Panels and What to Customize

### Row 1 — Overall Health Summary (Stat panels)

| Panel | Field to change | SPL hint |
|---|---|---|
| Total API Calls | index, sourcetype | `\| stats count as TotalCalls` |
| Success Rate % | `error_code` field name | `eval is_success=if(...)` |
| Failure Rate % | error code prefix (`5%`) | Adjust LIKE pattern |
| Unique Endpoints | `function_id` field | `\| stats dc(APIEndPoint)` |
| Avg Response Time | `response_time_ms` field | `\| stats avg(response_time_ms)` |

### Row 2 — API Endpoint Health (Core CCAR Query)

This is the most important panel. The key SPL block to customize:

```spl
index="YOUR_INDEX" sourcetype=YOUR_SOURCETYPE logger="MetricLogger"
| rename function_id as function_id
| rename error-code as error_code
| eval APIEndPoint = case(
    function_id="FN001", "CreateOrder",   -- FORK: Add your function_id → name mappings here
    function_id="FN002", "UpdateOrder",
    function_id="FN003", "CancelOrder",
    true(), function_id                   -- fallback: use raw ID
  )
| fields _time, APIEndPoint, error_code
| bucket span=$time_range$ _time
| stats count as Total,
        count(eval(error_code>=0 OR error_code LIKE "4%")) as Success,
        count(eval(error_code LIKE "5%")) as Failure
  by _time, APIEndPoint
| eval FailurePct=(Failure*100/Total)
| eval SuccessPct=(Success*100/Total)
| fields - Total Success Failure
```

**What to change:**
- Replace `function_id` with your endpoint identifier field
- Replace `error-code` with your error field (note: Splunk renames hyphenated fields)
- Update the `case()` block with your actual function IDs and readable names
- Adjust `error_code LIKE "5%"` if your failure codes use a different convention

### Row 3 — Error Code Analysis

- **Pie chart:** Update `error_label=case(...)` to add your custom error code labels
- **Time series:** No changes needed if `error_code` is already updated above

### Row 4 — Infrastructure Metrics

| Panel | Default field | Replace with |
|---|---|---|
| CPU Usage | `process_cpu_usage` | Your CPU metric field name |
| Heap Memory | `jvm_memory_used_bytes`, `jvm_memory_max_bytes` | Your JVM/memory metric fields |
| HTTP Requests Failed | `status` field with `^[45]` regex | Your HTTP status field |

### Row 5 — Business Context (LOB Lookup)

The table panel uses a Splunk lookup file. To enable it:
1. Upload `lob_lookup.csv` to Splunk (**Settings → Lookups → Lookup table files**)
2. Define lookup in Splunk (**Settings → Lookups → Lookup definitions**)
3. Replace `lob_lookup.csv` in the query with your lookup file name
4. Replace `product_id` with your join field

**Lookup CSV format example:**
```csv
product_id,lob,product_name
FN001,Retail,Create Order Service
FN002,Retail,Update Order Service
FN003,Corporate,Cancel Order Service
```

### Row 6 — SLA / Compliance

Change the SLA target threshold (currently 99%):
- Edit the gauge panel → Field config → Thresholds → change `99` to your SLA value
- Edit the time series panel → same change in Field config

---

## 6. Common SPL Patterns Reference

### Time bucketing
```spl
| bucket span=1h _time
| timechart span=1h avg(my_metric)
```

### Field renaming (for hyphenated field names)
```spl
| rename error-code as error_code
```

### Conditional field mapping
```spl
| eval status_label = case(
    status="200", "OK",
    status="404", "Not Found",
    status="500", "Internal Error",
    true(), "Unknown"
  )
```

### Success/Failure rate calculation
```spl
| stats count as Total,
        count(eval(status LIKE "2%")) as Success,
        count(eval(status LIKE "5%")) as Failure by endpoint
| eval SuccessPct = round(Success*100/Total, 2)
| eval FailurePct = round(Failure*100/Total, 2)
```

### Business lookup join
```spl
| lookup my_lookup.csv key_field OUTPUT lob_name, owner
| fillnull value="Unknown" lob_name owner
```

---

## 7. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| "No data" on all panels | Data source not connected | Re-test data source in **Settings → Data Sources** |
| "No data" on specific panel | Wrong index/sourcetype | Check variables at top of dashboard; verify index exists in Splunk |
| Hyphenated field missing | Splunk auto-renames `error-code` → `error_code` in some versions | Add `\| rename error-code as error_code` explicitly |
| Lookup not joining | Lookup file not defined in Splunk | Upload CSV and create lookup definition in Splunk Settings |
| Gauge shows 0% success | Error code logic inverted | Check `eval is_success` condition — flip the `LIKE "5%"` vs non-5xx logic |
| Time series gaps | Bucket span too large for selected window | Reduce `time_range` variable or widen time picker |
| Plugin not found | Splunk plugin not installed | **Grafana → Plugins → Install** `grafana-splunk-datasource` |

---

## 8. Best Practices

- **Modularize panels:** Create one row per business domain (Payments, Orders, Auth) so teams can collapse unrelated rows
- **Parameterize filters:** Use Grafana variables for index, sourcetype, and environment — avoid hardcoding
- **Standardize field names:** Agree on field naming conventions (e.g., `error_code`, `response_ms`) across services to enable cross-team dashboard reuse
- **Document query logic:** Add panel descriptions (via the panel title → Edit → Description field) explaining what each query measures
- **Version your fork:** Prefix your dashboard title with your team name and date, e.g., `[PaymentsTeam 2026-03] CCAR Health`
- **Validate with Splunk:** Test all SPL queries in the Splunk Search UI before pasting into Grafana, especially case/eval logic

---

## 9. Migration Reference: Grafana Prometheus → Splunk

| Step | Prometheus (Grafana) | Splunk (SPL) |
|---|---|---|
| Identify metrics | List PromQL metrics (e.g., `process_cpu_usage`) | Find equivalent fields in Splunk index/sourcetype |
| Field mapping | Prometheus labels → `{application_id="..."}` | SPL field extraction: `\| eval`, `\| rename` |
| Query translation | `sum(metric{}) by (label)` | `\| stats sum(metric) by label` |
| Time bucketing | Prometheus time selectors | `\| bucket span=1h _time` or `\| timechart` |
| Aggregation | `sum()`, `max()`, `avg()` | `\| stats sum()`, `max()`, `avg()` |
| Filtering | `{status!~"2.."}` | `\| where NOT match(status, "^2")` |
| Visualization | Grafana panels (graphs, tables) | Same Grafana panels — only query changes |
| Business context | Use labels for LOB/product mapping | Use `\| lookup` for LOB/Product Name tables |
| Testing | Compare PromQL and SPL for same time period | Run both in parallel, validate numbers match |
| Documentation | Document PromQL queries and panels | Document SPL queries — add `\| notes` comments |

---

*Generated for CLR-3973 based on CLR-3774 research. Template file: `grafana/splunk-dashboard-template.json`*
