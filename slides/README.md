# Slides: Scripts vs Terraform

`scripts-vs-terraform.pdf` compares the v0.1 AWS CLI scripts (repo root) with the v0.2 Terraform configuration (`terraform/`).

The source is a [Marp](https://marp.app) deck. To rebuild (needs Node ≥ 18 and Chrome; `--html` is required for the two-column layout):

```bash
npx @marp-team/marp-cli@4.5.1 --html --allow-local-files --pdf scripts-vs-terraform.md -o scripts-vs-terraform.pdf
```

`architecture.svg` is rendered from `architecture.mmd` (the diagram in the top-level README, laid out left-to-right):

```bash
npx @mermaid-js/mermaid-cli -i architecture.mmd -o architecture.svg -b white
```
