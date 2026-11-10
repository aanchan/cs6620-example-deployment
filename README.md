## Repository layout

| Path | What it is |
|---|---|
| `00_vars.sh` … `07_teardown.sh` | **v0.1**: the stack built with AWS CLI bash scripts (documented below) |
| `terraform/` | **v0.2**: the same stack as Terraform, parameterised per environment (`demo.tfvars`, `production.tfvars`) |
| `slides/` | Lecture deck comparing the two: [`scripts-vs-terraform.pdf`](slides/scripts-vs-terraform.pdf) |

---

# v0.1 Architecture

## Diagram

```mermaid
flowchart TB
    classDef user        fill:#dbeafe,stroke:#3b82f6,color:#1e3a5f
    classDef cicd        fill:#1f2937,stroke:#374151,color:#f9fafb
    classDef cdn         fill:#7c3aed,stroke:#5b21b6,color:#fff
    classDef s3          fill:#166534,stroke:#14532d,color:#fff
    classDef alb         fill:#c2410c,stroke:#9a3412,color:#fff
    classDef nat         fill:#0369a1,stroke:#075985,color:#fff
    classDef ec2         fill:#b45309,stroke:#92400e,color:#fff
    classDef sg          fill:#e5e7eb,stroke:#6b7280,color:#374151
    classDef subnet_pub  fill:#fef9c3,stroke:#ca8a04,color:#374151
    classDef subnet_priv fill:#fce7f3,stroke:#db2777,color:#374151

    %% External actors
    WSUser["🌐 Browser\nWebSocket client"]:::user
    WebUser["🌐 Browser\nFrontend user"]:::user
    GHA["⚙️ GitHub Actions\nCI/CD pipeline"]:::cicd

    %% Frontend delivery
    CF["☁️ CloudFront CDN\nhttps://demo.example.com"]:::cdn
    S3FE["🪣 S3 Bucket\nFrontend static files"]:::s3

    %% Model storage
    S3M["🪣 S3 Bucket\nModel storage"]:::s3

    subgraph VPC["AWS VPC — 10.0.0.0/16  (ca-central-1)"]

        subgraph PubSubnets["Public Subnets — 10.0.1.0/24 and 10.0.2.0/24"]
            ALB["⚖️ Application Load Balancer\n:80 → redirect HTTPS\n:443 → forward to EC2:8765\nHealth check → EC2:8080/health"]:::alb
            NAT["🔀 NAT Gateway\n+ Elastic IP\nOutbound internet for private subnet"]:::nat
        end

        subgraph PrivSubnet["Private Subnet — 10.0.10.0/24"]
            EC2["🖥️ EC2  g4dn.xlarge\nDeep Learning AMI\n━━━━━━━━━━━━━━━━━━━━\nDocker: nemo-decoder\n:8765 WebSocket server\n:8080 Health check HTTP"]:::ec2
        end

    end

    %% WebSocket user flow
    WSUser     -->|"wss:// port 443"| ALB
    ALB        -->|"ws:// port 8765"| EC2

    %% Frontend user flow
    WebUser    -->|"https"| CF
    CF         -->|"http origin"| S3FE

    %% GitHub Actions deployment flows
    GHA        -->|"SSM SendCommand\n(no SSH needed)"| EC2
    GHA        -->|"s3 sync + CloudFront\ninvalidation"| S3FE
    GHA        -->|"s3 cp deploy-trigger.txt\nmodel version check"| S3M

    %% EC2 outbound
    EC2        -->|"model download\nvia NAT"| S3M
    EC2        -->|"Docker Hub pull\nHuggingFace download\nvia NAT"| NAT
```

---

## Traffic Flows

| Flow | Path | Notes |
|---|---|---|
| **WebSocket** | Browser → ALB:443 → EC2:8765 | ALB terminates SSL. EC2 has no public IP |
| **Frontend** | Browser → CloudFront → S3 | Static Next.js export, SPA routing via 404→index.html |
| **Backend deploy** | GitHub Actions → SSM → EC2 | Shell commands over SSM, no open SSH port |
| **Frontend deploy** | GitHub Actions → S3 sync → CloudFront invalidation | WebSocket URL baked in at `npm run build` |
| **Model download** | EC2 → NAT Gateway → S3 | EC2 uses IAM role for S3 auth, routes out via NAT |
| **EC2 outbound** | EC2 → NAT Gateway → internet | Docker Hub pulls, HuggingFace model downloads |

---

## Security Groups

| Group | Attached to | Inbound | Outbound |
|---|---|---|---|
| `nemo-alb-sg` | ALB | 80/tcp from anywhere, 443/tcp from anywhere | all |
| `nemo-decoder-sg` | EC2 | 8765/tcp from `nemo-alb-sg`, 8080/tcp from `nemo-alb-sg` | all |

The EC2 security group references the ALB security group as its source — not a CIDR range.
This means only traffic that passed through the ALB can reach the EC2, regardless of IP.

---

## Script Reference

### `00_vars.sh` — Variable definitions
Defines all resource IDs and configuration values as shell environment variables.
Every other script sources this file first with `source 00_vars.sh`.
Values start as placeholders and get filled in as each script runs.

### `01_networking.sh` — VPC and network topology
Creates the foundational network layer in this order:

1. **VPC** (`10.0.0.0/16`) with DNS hostnames enabled
2. **Two public subnets** across availability zones 1a and 1b — used by the ALB for redundancy
3. **One private subnet** in 1a — where the EC2 instance lives, no public IP
4. **Internet Gateway** — attached to the VPC, enables inbound and outbound internet for the public subnets
5. **Elastic IP + NAT Gateway** — sits in the public subnet, gives the private EC2 a route to the internet for outbound traffic without exposing it with a public IP
6. **Public route table** — routes `0.0.0.0/0` via the Internet Gateway, associated with both public subnets
7. **Private route table** — routes `0.0.0.0/0` via the NAT Gateway, associated with the private subnet

All subsequent scripts depend on the VPC and subnet IDs this produces.

### `02_security_groups.sh` — Firewall rules
Creates two security groups that enforce the network boundary:

- **nemo-alb-sg** — attached to the ALB. Allows HTTP (80) and HTTPS (443) from any IP on the internet.
- **nemo-decoder-sg** — attached to the EC2. Allows ports 8765 and 8080 **only from `nemo-alb-sg`**, not from any CIDR range.

The source being a security group rather than an IP range is the key design decision here.
Even if someone discovered the EC2's private IP, they could not reach it without passing through the ALB.

### `03_iam.sh` — Identity and access
Creates all IAM resources needed for the deployment:

- **nemo-decoder-ec2-role** — attached to the EC2 instance. Grants SSM access (so GitHub Actions can run remote commands) and read-only access to the S3 models bucket.
- **OIDC provider** — registers GitHub's identity provider with AWS so GitHub Actions can request temporary credentials without storing any long-term AWS keys in the repository.
- **GitHubActions-SpeechRecognitionBackend** — assumed by the backend workflow. Scoped to the specific GitHub repo. Grants SSM `SendCommand` and S3 model read access.
- **GitHubActions-SpeechRecognitionFrontend** — assumed by the frontend workflow. Scoped to the specific GitHub repo. Grants S3 write access to the frontend bucket and CloudFront invalidation.

### `04_compute.sh` — EC2 instance
Launches the GPU instance that runs the NeMo decoder:

- **Deep Learning AMI** — comes with CUDA and NVIDIA drivers pre-installed, no manual driver setup required
- **g4dn.xlarge** — 1× NVIDIA T4 GPU (16GB), 4 vCPUs, 16GB RAM
- Placed in the **private subnet** with the EC2 security group and instance profile attached
- **100GB gp3** root volume for Docker images and model cache
- No public IP — all access is through the ALB (WebSocket) or SSM (deployments)

Includes a command to look up the latest Deep Learning AMI ID for the region.

### `05_load_balancer.sh` — Application Load Balancer
Creates the public-facing entry point for WebSocket traffic:

- **ALB** — internet-facing, spanning both public subnets for high availability
- **WebSocket target group** — forwards to EC2 port 8765, health-checked via port 8080 `/health`
- **Health target group** — forwards to EC2 port 8080, used for health monitoring
- **HTTPS listener (443)** — terminates SSL using an ACM certificate, forwards to the WebSocket target group
- **HTTP listener (80)** — permanently redirects all traffic to HTTPS

> The ACM certificate must already exist in `ca-central-1` before this script runs.
> The ALB DNS name it produces is used as the WebSocket URL in the frontend build.

### `06_frontend.sh` — S3 and CloudFront
Creates the static website infrastructure for the Next.js frontend:

- **S3 bucket** — globally unique name (random suffix), configured for static website hosting. Both the index document and error document are set to `index.html` to support client-side SPA routing.
- **Bucket policy** — allows public read access to all objects
- **CloudFront distribution** — global CDN pointing at the S3 website endpoint. Enforces HTTPS, compresses assets, uses `PriceClass_100` (North America + Europe edges), rewrites 404s to `index.html`.

> CloudFront distributions take 10–15 minutes to propagate globally after creation.
> The ACM certificate for CloudFront must be created in `us-east-1`, not `ca-central-1` —
> CloudFront only accepts certificates from us-east-1.

### `07_teardown.sh` — Full infrastructure teardown
Deletes all v0.1 resources in the correct order to avoid AWS dependency errors.
Prompts for confirmation before proceeding.

**Only run this after v0.2 production is stable and DNS has been switched.**

Deletion order:
1. EC2 instance — must be terminated before security groups can be deleted
2. ALB and listeners — deleted together
3. Target groups
4. NAT Gateway — costs ~$33 USD/month even when idle, priority to remove
5. Elastic IP release
6. Security groups — can only be deleted after all attached resources are gone
7. Subnets
8. Internet Gateway — must be detached from VPC before deletion
9. Route tables
10. VPC
11. CloudFront — must be disabled first, takes ~15 minutes, then deleted
12. S3 frontend bucket — must be emptied before deletion
13. IAM roles, instance profiles, and inline policies
