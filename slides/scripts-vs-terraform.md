---
marp: true
paginate: true
title: Scripts vs Terraform
description: The same AWS stack built twice — once with AWS CLI bash scripts, once with Terraform
style: |
  :root {
    --ink: #1c2230;
    --muted: #5b6475;
    --accent: #7b42bc;      /* terraform purple */
    --accent2: #c2570c;     /* bash / aws orange */
    --rule: #e3e6ec;
    --code-bg: #f5f6f8;
  }
  section {
    font-family: "Inter", "Helvetica Neue", Arial, sans-serif;
    color: var(--ink);
    background: #ffffff;
    font-size: 25px;
    padding: 56px 64px 48px;
    justify-content: flex-start;
  }
  h1 { font-size: 46px; color: var(--ink); margin: 0 0 18px; letter-spacing: -0.5px; }
  h2 { font-size: 36px; color: var(--ink); margin: 0 0 18px; letter-spacing: -0.3px;
       border-bottom: 3px solid var(--rule); padding-bottom: 10px; }
  h3 { font-size: 22px; margin: 0 0 8px; text-transform: uppercase; letter-spacing: 1px; }
  strong { color: var(--ink); }
  a { color: var(--accent); }
  code { background: var(--code-bg); border-radius: 4px; padding: 1px 5px; font-size: 0.88em;
         font-family: "JetBrains Mono", "Fira Code", Menlo, Consolas, monospace; color: var(--ink); }
  pre { background: var(--code-bg); border: 1px solid var(--rule); border-radius: 8px;
        padding: 14px 16px; margin: 6px 0; line-height: 1.35; }
  pre code { font-size: 16px; background: none; padding: 0; }
  table { border-collapse: collapse; font-size: 20px; width: 100%; }
  th { background: var(--code-bg); text-align: left; }
  th, td { border: 1px solid var(--rule); padding: 6px 12px; }
  blockquote { border-left: 4px solid var(--accent); color: var(--muted); margin: 14px 0;
               padding: 4px 16px; font-size: 21px; }
  section::after { color: var(--muted); font-size: 16px; }
  .cols { display: grid; grid-template-columns: 1fr 1fr; gap: 28px; }
  .cols > div { min-width: 0; }
  .bash h3 { color: var(--accent2); }
  .tf h3 { color: var(--accent); }
  .small { font-size: 19px; color: var(--muted); }
  .tag { display: inline-block; font-size: 15px; padding: 2px 10px; border-radius: 999px;
         background: var(--code-bg); color: var(--muted); margin-right: 6px; }
  section.dense pre code { font-size: 13px; }
  section.dense pre { line-height: 1.25; }
  section.dense h2 { margin-bottom: 10px; }
  section.dense pre { padding: 10px 14px; }
  section.diagram img { display: block; margin: 0 auto 6px; }
  section.diagram h2 { margin-bottom: 8px; }
  section.title, section.divider { display: flex; flex-direction: column; }
  section.title { justify-content: center; background: #1c2230; color: #f4f5f8; }
  section.title h1 { color: #ffffff; font-size: 60px; }
  section.title p { color: #b9c0cf; }
  section.title strong { color: #d6b8ff; }
  section.title::after { display: none; }
  section.divider { justify-content: center; }
  section.divider h1 { font-size: 52px; color: var(--accent); }
---

<!-- _class: title -->

# Scripts vs Terraform

One AWS stack, built twice

**v0.1** — 8 bash scripts calling the AWS CLI
**v0.2** — 11 Terraform files

<span class="small">Code: github.com/aanchan/cs6620-example-deployment · scripts at the root, Terraform in `terraform/`</span>

---

<!-- _class: diagram -->

## The architecture

![w:1020](architecture.svg)

<span class="small">Drawn for v0.1 (`10.0.0.0/16`). v0.2 has the same layout in `10.1.0.0/16` with environment-suffixed names.</span>

---

## The stack

Same architecture both times:

- **VPC**: 2 public subnets + 1 private subnet, internet gateway, NAT gateway
- **ALB** (public) → **GPU EC2** `g4dn.xlarge` (private, no public IP)
- **S3 + CloudFront** for the static frontend
- **IAM**: EC2 instance role, plus two GitHub Actions OIDC roles

| | v0.1 scripts | v0.2 Terraform |
|---|---|---|
| Files | 8 `.sh` | 11 `.tf` + 2 `.tfvars` |
| Lines | ~1,000 | ~740 (incl. outputs and variables) |
| Teardown | 199-line script | `terraform destroy` |
| Environments | one, hardcoded | `demo.tfvars`, `production.tfvars` |

---

## Two mental models

<div class="cols">
<div class="bash">

### Script: a recipe

"Run these API calls, in this order."

- You own the **order**
- You own the **IDs** passed between steps
- You own **knowing what already exists**
- Code describes a *process*

</div>
<div class="tf">

### Terraform: a reconciler

"This is what should exist."

- **Desired state** (`.tf`)
- **Recorded state** (`tfstate`)
- **Real world** (AWS APIs)
- `plan` = diff of the three → `apply` = the API calls

</div>
</div>

> Terraform still makes the same `CreateVpc` and `CreateSubnet` API calls. The difference is who works out *which* calls and *in what order*.

---

## Creating the VPC and a subnet

<div class="cols">
<div class="bash">

### `01_networking.sh`

```bash
VPC_ID=$(aws ec2 create-vpc \
  --cidr-block $VPC_CIDR \
  --query 'Vpc.VpcId' --output text)

aws ec2 modify-vpc-attribute \
  --vpc-id $VPC_ID --enable-dns-hostnames

aws ec2 create-tags --resources $VPC_ID \
  --tags Key=Name,Value=nemo-vpc

SUBNET_PUBLIC_1A=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block 10.0.1.0/24 \
  --availability-zone ${AWS_REGION}a \
  --query 'Subnet.SubnetId' --output text)
```

</div>
<div class="tf">

### `networking.tf`

```hcl
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = { Name = "nemo-vpc-${var.environment}" }
}

resource "aws_subnet" "public_1a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 1)
  availability_zone = "${var.aws_region}a"
}
```

</div>
</div>

<span class="small">One API call per attribute vs one block per resource. `--profile` / `--region` flags are left off the bash side here. The real scripts repeat them on every call.</span>

---

## Who keeps track of the IDs?

<div class="cols">
<div class="bash">

### You do

Every script ends like this:

```bash
echo "=== Networking Complete.
      Save these values to 00_vars.sh ==="
echo "VPC_ID=$VPC_ID"
echo "SUBNET_PUBLIC_1A=$SUBNET_PUBLIC_1A"
```

…and `00_vars.sh` begins as placeholders:

```bash
export VPC_ID="<VPC_ID>"
export SG_ALB="<ALB_SECURITY_GROUP_ID>"
export INSTANCE_ID="<EC2_INSTANCE_ID>"
```

Script order (`01_` → `07_`) **is** the dependency graph, and only humans know it.

</div>
<div class="tf">

### The graph does

```hcl
resource "aws_instance" "nemo_decoder" {
  subnet_id = aws_subnet.private_1a.id
  vpc_security_group_ids =
    [aws_security_group.ec2.id]
  iam_instance_profile =
    aws_iam_instance_profile.ec2.name
}
```

Each reference is a **graph edge**. Terraform:

- orders the creates
- runs independent creates in parallel
- reverses the order for `destroy`

Try `terraform graph`.

</div>
</div>

---

<!-- _class: dense -->

## Security groups referencing security groups

<div class="cols">
<div class="bash">

### `02_security_groups.sh`

```bash
SG_EC2=$(aws ec2 create-security-group \
  --group-name nemo-decoder-sg \
  --vpc-id $VPC_ID \
  --query 'GroupId' --output text)

# WebSocket from ALB only
aws ec2 authorize-security-group-ingress \
  --group-id $SG_EC2 \
  --protocol tcp --port 8765 \
  --source-group $SG_ALB

# Health check from ALB only
aws ec2 authorize-security-group-ingress \
  --group-id $SG_EC2 \
  --protocol tcp --port 8080 \
  --source-group $SG_ALB
```

</div>
<div class="tf">

### `security_groups.tf`

```hcl
resource "aws_security_group" "ec2" {
  name   = "nemo-decoder-sg-${var.environment}"
  vpc_id = aws_vpc.main.id

  ingress {
    from_port       = 8765
    to_port         = 8765
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
}
```

</div>
</div>

<span class="small">Inline `ingress` blocks mean the resource owns the **whole** rule set. A rule someone adds in the console shows up as drift and gets removed on the next apply.</span>

---

## IAM policies: JSON inside bash vs `jsonencode()`

<div class="cols">
<div class="bash">

### `03_iam.sh`

```bash
aws iam put-role-policy \
  --role-name nemo-decoder-ec2-role \
  --policy-name S3ModelAccess \
  --policy-document "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [{
      \"Effect\": \"Allow\",
      \"Action\": [\"s3:GetObject\",
                   \"s3:ListBucket\"],
      \"Resource\": [
        \"arn:aws:s3:::${S3_MODELS}\",
        \"arn:aws:s3:::${S3_MODELS}/*\"
      ]}]}"
```

Double quotes so `${S3_MODELS}` expands, so every JSON quote needs escaping.

</div>
<div class="tf">

### `iam.tf`

```hcl
resource "aws_iam_role_policy" "ec2_s3_models" {
  name = "S3ModelAccess"
  role = aws_iam_role.ec2.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:ListBucket"]
      Resource = [
        data.aws_s3_bucket.models.arn,
        "${data.aws_s3_bucket.models.arn}/*"
      ]
    }]
  })
}
```

</div>
</div>

---

<!-- _class: dense -->

## Looking up things you don't own

<div class="cols">
<div class="bash">

### A comment telling you what to run

```bash
# AMI: Find the latest Deep Learning AMI:
#   aws ec2 describe-images \
#     --owners amazon \
#     --filters "Name=name,Values=..." \
#     --query 'sort_by(Images,
#              &CreationDate)[-1].ImageId'
```

Then paste the result into `AMI_ID=` in `00_vars.sh`.

</div>
<div class="tf">

### `data` sources

```hcl
data "aws_ami" "deep_learning" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["Deep Learning OSS Nvidia ..."]
  }
}

# Created by v0.1. Read, not managed.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}
data "aws_s3_bucket" "models" {
  bucket = var.s3_models_bucket
}
```

</div>
</div>

> `data` is **read-only**: `destroy` never deletes the shared bucket or OIDC provider. Watch out: `most_recent = true` means a new AMI can **replace your instance**.

---

## Random names: run once vs stored once

<div class="cols">
<div class="bash">

### `06_frontend.sh`

```bash
# Bucket name must be globally unique
S3_FRONTEND="speech-recognition-frontend-\
$(openssl rand -hex 4)"

aws s3api create-bucket --bucket $S3_FRONTEND ...
```

Run it again and you get **a second bucket** with a new name. The first one is orphaned.

</div>
<div class="tf">

### `storage.tf`

```hcl
resource "random_id" "frontend_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "frontend" {
  bucket = "nemo-frontend-${var.environment}-
            ${random_id.frontend_suffix.hex}"
}                          # (wrapped for the slide)
```

`random_id` is a **resource**. Its value is generated once and stored in state, so the name is stable on every apply.

</div>
</div>

<span class="small">Why not `uuid()`? Functions run again on every plan, so the bucket name would change and force a replace each time.</span>

---

## Run it twice

<div class="cols">
<div class="bash">

### `bash 01_networking.sh` (2nd time)

- `create-vpc` succeeds → **second VPC**
- second set of subnets, second IGW
- `allocate-address` → **second Elastic IP**
- `create-nat-gateway` → **second NAT** (~$33/mo)

Nothing errors. You just pay twice.

Some calls *do* fail on rerun (`create-role`: `EntityAlreadyExists`), and then `set -e` stops the script halfway.

</div>
<div class="tf">

### `terraform apply` (2nd time)

```
No changes. Your infrastructure matches
the configuration.
```

Creates are **idempotent** because of state: Terraform knows `aws_vpc.main` is `vpc-0abc…`.

</div>
</div>

> Making scripts idempotent means writing `describe` → `if exists` → `else create` around **every** resource. That's most of a Terraform provider.

---

## Partial failure

During the v0.2 apply, the GPU instance failed:

```
Error: creating EC2 Instance: ... VcpuLimitExceeded: You have requested more
vCPU capacity than your current vCPU limit of 4 allows ...
```

<div class="cols">
<div class="bash">

### If this were `04_compute.sh`

- VPC, SGs, IAM already exist (earlier scripts)
- Fix the quota, rerun `04_compute.sh`
- Works here because each script is small and you wrote down the IDs
- With a failure *mid-script*, you check the console to see what got created

</div>
<div class="tf">

### What Terraform did

- Every resource that succeeded is **in state**
- Fix the quota, run `terraform apply` again
- Plan shows only the instance and what depends on it
- Nothing is created twice

</div>
</div>

---

## State: `00_vars.sh` *is* a state file

<div class="cols">
<div class="bash">

### v0.1

- `00_vars.sh`: hand-edited, local
- Holds IDs only, not attributes
- Can go stale without anyone noticing
- Shared via… copy-paste? git?

</div>
<div class="tf">

### v0.2: `main.tf`

```hcl
backend "s3" {
  bucket  = "nemo-terraform-state-<acct>"
  key     = "v02/terraform.tfstate"
  region  = "ca-central-1"
}
```

- Full attributes of every resource
- Remote and shared
- Versioned (if bucket versioning is on)

</div>
</div>

> **Discussion:** this backend has no lock (`use_lockfile = true`, Terraform ≥ 1.10). What happens if two people run `apply` at the same time? Did v0.1 have this problem too?

---

## `plan`: see the change before it happens

```
Plan: 34 to add, 0 to change, 0 to destroy.
```

v0.2 was applied in **stages** with saved plans: `stage1.tfplan` … `stage5b.tfplan`

```bash
terraform plan -var-file=demo.tfvars -target=... -out=stage1.tfplan
terraform apply stage1.tfplan
```

Then this, after a failed partial apply:

```
Error: Saved plan is stale
The given plan file can no longer be applied because the state was
changed by another operation after the plan was created.
```

<span class="small">A saved plan is tied to the exact state it was computed from. That protects you: you can't apply a diff that no longer matches reality. Scripts have no equivalent. The closest is `--dry-run` on *some* EC2 calls.</span>

---

## Teardown

<div class="cols">
<div class="bash">

### `07_teardown.sh`: 199 lines

Order written by hand:

1. terminate EC2 → `wait`
2. delete ALB → **`sleep 30`**
3. target groups
4. NAT → `wait` → release EIP
5. SGs → subnets → IGW → RTBs → VPC
6. CloudFront: get ETag → **disable** → wait ~15 min → get new ETag → delete
7. **empty** bucket → delete bucket
8. IAM: detach → delete inline → delete role

</div>
<div class="tf">

### Terraform

```bash
terraform destroy -var-file=demo.tfvars
```

- Order = **reverse of the graph**
- Provider knows CloudFront has to be disabled before it can be deleted
- Provider knows how long to wait

<br>

> Since v0.1 has no state, Terraform can't touch it. Upside: running `destroy` on v0.2 **can't accidentally delete v0.1**.

</div>
</div>

---

## Environments

<div class="cols">
<div class="bash">

### v0.1: hardcoded

```bash
--tags Key=Name,Value=nemo-vpc
--cidr-block 10.0.1.0/24
--role-name nemo-decoder-ec2-role
"...sub": "repo:<org>/<repo>:*"
```

A second environment means copying the scripts and running find-and-replace.

Note the `:*`: **any branch** can assume the deploy role.

</div>
<div class="tf">

### v0.2: variables

```hcl
# demo.tfvars
environment   = "v02-demo"
deploy_branch = "v0.2-demo"

# production.tfvars
environment   = "v02-production"
deploy_branch = "main"
```

```hcl
# iam.tf trust condition (wrapped)
"...sub" = "repo:${var.github_org}/
            ${var.backend_repo}:ref:refs/
            heads/${var.deploy_branch}"
```

</div>
</div>

<span class="small">Using variables made it easy to tighten the OIDC trust to a single branch. Terraform didn't require that, but it made it cheap.</span>

---

## Two regions: a comment vs a provider alias

<div class="cols">
<div class="bash">

### `06_frontend.sh`

```bash
# Note: ACM certificate for CloudFront
# must be in us-east-1
```

You have to remember to pass `--region us-east-1` when creating the certificate.

</div>
<div class="tf">

### `main.tf` + `cdn.tf`

```hcl
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

resource "aws_acm_certificate" "frontend" {
  provider    = aws.us_east_1
  domain_name = var.frontend_domain
  ...
}
```

</div>
</div>

> The rule is now written in code, so it can't be forgotten.

---

## Drift

Someone opens port 22 on `nemo-decoder-sg` in the console "just to debug".

<div class="cols">
<div class="bash">

### Scripts

- Nothing notices
- `00_vars.sh` still has the same SG ID, so it looks fine
- Finding it means an audit, or AWS Config

</div>
<div class="tf">

### Terraform

```
~ resource "aws_security_group" "ec2" {
  ~ ingress = [
      - { from_port = 22, to_port = 22, ... },
        # (2 unchanged elements hidden)
    ]
  }
Plan: 0 to add, 1 to change, 0 to destroy.
```

Every `plan` checks for drift.

</div>
</div>

---

<!-- _class: divider -->

# What went wrong in the real apply

---

## Plan passes ≠ apply passes

The first version of the SG description had an em dash in it:

```hcl
description = "ALB — allows public HTTP and HTTPS"
```

```
Error: creating Security Group (nemo-alb-sg-v02-demo): ... InvalidParameterValue:
Value (ALB — allows public HTTP and HTTPS) for parameter GroupDescription is
invalid. Character sets beyond ASCII are not supported.
```

- `plan` checks **types and the schema**. Rules like this one are enforced by **AWS at apply time**.
- Same for quota limits (`VcpuLimitExceeded`), name collisions and IAM permissions
- Scripts fail on the same errors, just with no plan step first

---

## Terraform needs more read permissions than the scripts

The deployer role kept getting 403s on calls the scripts **never made**:

| Resource | Permission it needed |
|---|---|
| `aws_eip.nat` | `ec2:DescribeAddressesAttribute` |
| `aws_s3_bucket.frontend` | `s3:GetBucketTagging`, `s3:GetBucketAcl` |
| `aws_instance.nemo_decoder` | `ec2:DescribeInstanceAttribute` |
| `aws_lb_listener.*` | `elasticloadbalancing:DescribeListenerAttributes` |
| `aws_iam_role_policy.*` | `iam:GetRolePolicy` |

**Why:** after every create, the provider **reads back every attribute** to fill in state and check for drift. A script that only creates never has to read anything back.

<span class="small">Least privilege is harder to get right for Terraform than for scripts. The fix was managed policies instead of an ever-growing custom list.</span>

---

## A bug Terraform can't catch

`iam.tf`: the frontend deploy role's CloudFront permission:

```hcl
Resource = "arn:aws:cloudfront::${data.aws_iam_openid_connect_provider.github.id}
            :distribution/${aws_cloudfront_distribution.frontend.id}"   # (wrapped)
```

The intent was the account ID. But a data source's `.id` here is the provider's **ARN**:

```
arn:aws:cloudfront::arn:aws:iam::<acct>:oidc-provider/token.actions...:distribution/E1ABC...
```

- Valid HCL ✔ · valid string ✔ · `plan` ✔ · `apply` ✔
- The policy **never matches** → frontend workflow gets `AccessDenied` on `CreateInvalidation`

Fix: reference the attribute that already exists:

```hcl
Resource = aws_cloudfront_distribution.frontend.arn
```

---

## Where scripts still win

- **Discovery and one-off reads**: `infrastructure_values_v01.txt` came from a read-only `infra-reader` profile running `describe-*` calls
- **Imperative operations**: deploys over SSM (`ssm send-command`), `s3 sync`, CloudFront invalidations, restarting a container. These are **actions**, not desired state.
- **Learning the API**: writing `07_teardown.sh` teaches you how AWS dependencies work
- **Tiny, short-lived setups** where state would cost more than it saves

> In this project: **Terraform for infrastructure**, **CLI inside GitHub Actions for deploys**.

---

## What Terraform costs you

- **State is now critical infrastructure**: lose it and Terraform forgets everything; corrupt it and it's worse
- **Secrets end up in state** in plaintext, so lock down the state bucket
- **Locking**: needed as soon as more than one person (or CI) runs apply
- **Provider upgrades**: `~> 5.0` and `.terraform.lock.hcl`; new versions can change behaviour
- **Escape hatches** (`-target`, `state rm`, `import`) are powerful and easy to misuse
- **Things already built by hand** (v0.1) need `import` blocks to come under Terraform

---

## Mapping: script → Terraform

| v0.1 script | v0.2 file(s) | Notes |
|---|---|---|
| `00_vars.sh` | `variables.tf`, `*.tfvars`, **state** | inputs vs outputs now separate |
| `01_networking.sh` | `networking.tf` | `cidrsubnet()` replaces hardcoded CIDRs |
| `02_security_groups.sh` | `security_groups.tf` | |
| `03_iam.sh` | `iam.tf` | OIDC provider is now a `data` source |
| `04_compute.sh` | `compute.tf` | AMI lookup is now a `data` source |
| `05_load_balancer.sh` | `load_balancer.tf` | + ACM cert created in code |
| `06_frontend.sh` | `storage.tf`, `cdn.tf` | `random_id` for the bucket suffix |
| `07_teardown.sh` | `terraform destroy` | |
| *echo "save these values"* | `outputs.tf` | |

---

## Exercises

1. **Draw the graph.** From the `.tf` files alone, sketch the dependency graph. Compare it with `terraform graph`. Which resources can be created in parallel?
2. **Make `01_networking.sh` idempotent.** Make it safe to rerun. Count the lines you add.
3. **Fix the CloudFront ARN bug**, then write a check (`terraform test`, `checkov`, or a policy simulator call) that would have caught it.
4. **Add state locking** to `main.tf`. Explain what failure it prevents.
5. **Bring v0.1 under Terraform.** Write `import` blocks for the v0.1 VPC and security groups. What does the first `plan` show?
6. **Drift drill.** Add a rule in the console, then run `plan`. Then do the same with a *separate* `aws_vpc_security_group_ingress_rule` resource. What's different?

---

## Takeaways

- Scripts describe **steps**. Terraform describes **end state** and works out the steps.
- The real difference is **state**: it gives you idempotency, drift detection, plans and ordered destroy.
- A reference like `aws_vpc.main.id` replaces a copy-paste step and is an edge in the dependency graph.
- `plan` doesn't catch everything: AWS rules, quotas, IAM permissions and **logic bugs** still show up at apply time or later.
- Use both: **Terraform for what should exist, scripts for things you do.**
