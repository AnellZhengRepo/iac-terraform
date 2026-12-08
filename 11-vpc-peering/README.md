# AWS Static Website Hosting with S3 & CloudFront (Terraform)

This project provisions a secure, serverless static website on AWS using **Amazon S3** for private object storage and **Amazon CloudFront** for global HTTPS content delivery. It follows modern Terraform best practices, including modular file separation, remote state management, **AWS IAM Identity Center (SSO)** authentication, and **Terraform v1.14+ native Actions** for automated cache invalidations.

---

## Architecture Diagram

```mermaid
flowchart TB
    User([End User / Browser]) -->|HTTPS Request| CF[Amazon CloudFront Distribution]
    
    subgraph AWS["AWS Cloud (us-east-1)"]
        CF -->|SigV4 Signed Request| OAC[Origin Access Control - OAC]
        OAC -->|Authorized Read| S3[(Amazon S3 Bucket\nPrivate Website Assets)]
        PAB[S3 Public Access Block\nAll Public Access Blocked] -.->|Protects| S3
        Policy[S3 Bucket Policy\nAllows Only CloudFront ARN] -.->|Secures| S3
        CF -.->|403 / 404 SPA Fallback| Index[/index.html - 200 OK/]
    end

    subgraph TF["Terraform Workflow (Local / CI)"]
        Files[Local www/ Folder\nindex.html, style.css, script.js] -->|aws_s3_object| S3
        Files -->|SHA1 Hash Trigger| Action[Native Terraform Action\naws_cloudfront_create_invalidation]
        Action -->|Invalidate /*| CF
        State[(S3 Remote Backend\nterraform.tfstate)] -.->|Tracks State| TF
    end
```

---

## How It Works

### 1. Private S3 Storage & Security Trio
Rather than enabling S3 Static Website Hosting (which requires making the bucket public over HTTP), this setup locks down the bucket completely and serves content exclusively through CloudFront using three security resources:
* **S3 Public Access Block (`aws_s3_bucket_public_access_block`):** Blocks all public ACLs and public bucket policies so direct S3 URLs cannot be accessed by the public.
* **Origin Access Control (`aws_cloudfront_origin_access_control`):** Configures CloudFront to sign every request sent to S3 using AWS Signature Version 4 (`sigv4`).
* **S3 Bucket Policy (`aws_s3_bucket_policy`):** Explicitly grants `s3:GetObject` permission **only** to the `https://amazonaws.com` service principal matching this specific CloudFront distribution ARN.

### 2. Automated Website File Uploads
* **Dynamic Object Sync (`aws_s3_object`):** Uses `fileset()` to recursively scan the `www/` directory, upload all assets (`index.html`, `style.css`, `script.js`), track file modifications via `filemd5()`, and assign proper `Content-Type` headers using a MIME-type lookup map in `locals.tf`.

### 3. Global CDN & SPA Error Routing
* **CloudFront Distribution (`aws_cloudfront_distribution`):** Serves the site globally over HTTPS (`redirect-to-https`) using the AWS-managed `Managed-CachingOptimized` cache policy (with Gzip/Brotli compression enabled).
* **Dynamic Custom Error Responses:** Uses a `dynamic` block to intercept `403 Forbidden` and `404 Not Found` responses from S3 and return `/index.html` with a `200 OK` status—enabling client-side routing for Single Page Applications (SPAs).

### 4. Cross-Platform Cache Invalidation (Terraform Native Action)
* **Automated Cache Clearing (`action "aws_cloudfront_create_invalidation"`):** Computes a combined SHA1 fingerprint of all files in `www/`. Whenever any file is added, modified, or deleted, `terraform_data` triggers a native Terraform Action (`after_create` / `after_update`) to invalidate `/*` directly via the AWS API—eliminating OS-dependent `local-exec` shell scripts.

---

## Project Structure

```text
10-static-website/
├── www/                  # Static website source files (HTML, CSS, JS)
├── backend.tf            # Remote S3 backend configuration with state locking
├── data.tf               # IAM policy document for CloudFront-to-S3 access
├── locals.tf             # Origin ID, MIME types map, SPA error codes, managed policy ID
├── main.tf               # S3 bucket, security policies, CloudFront distribution & invalidation action
├── output.tf             # Outputs live CloudFront URL, distribution ID, and S3 bucket name
├── provider.tf           # AWS provider configuration
└── variables.tf          # Configurable input variables (region, bucket prefix, price class, tags)
```

---

## Prerequisites & Usage

### Prerequisites
* **Terraform:** `v1.14.0+` (Required for native `action` blocks)
* **AWS Provider:** `v6.0+`
* **AWS Authentication:** Configured via **AWS IAM Identity Center (SSO)** (`AWS_PROFILE` environment variable) or IAM Role credentials.

### Deployment Steps

1. **Authenticate via AWS SSO:**
   ```bash
   aws sso login
   ```

2. **Initialize Terraform:**
   ```bash
   terraform init
   ```

3. **Preview Execution Plan:**
   ```bash
   terraform plan
   ```

4. **Deploy Infrastructure & Upload Website:**
   ```bash
   terraform apply
   ```
   Once complete, copy the **`website_url`** output (e.g., `https://cloudfront.net`) and open it in your browser.

5. **Clean Up Resources:**
   To avoid ongoing storage or request charges after testing, destroy all provisioned resources:
   ```bash
   terraform destroy
   ```
