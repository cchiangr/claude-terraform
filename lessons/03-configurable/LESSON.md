# Lesson 03: Make It Configurable 🎛️

## 🎯 Mission

The storefront works, but every value is hard-coded: the region, the profile, the bucket name, the tags, and on STACKIT the project ID (three times!). The Little Gamestore now wants **two copies** of the shop:
- **dev**: where new things are tried out, may be private
- **prod**: what customers see

You won't copy the code a second time. Instead you'll make **one** configuration that takes **inputs**:

```
              ┌──────────────────────────────┐
 inputs       │  variables.tf                │   environment = "dev"
 (variables)  │  var.environment, var.public │◄── terraform.tfvars / -var / TF_VAR_…
              └──────────────┬───────────────┘
                             ▼
 helpers      ┌──────────────────────────────┐
 (locals)     │  locals.tf                   │   name_prefix = "little-gamestore-dev"
              │  local.name_prefix, …        │   common_tags = { …, Environment = "dev" }
              └──────────────┬───────────────┘
                             ▼
 resources    main.tf, providers.tf  (use var.* and local.*, no hard-coded values)
                             ▼
 results      outputs.tf   bucket_name, website_url, …
 (outputs)
```

This is the **variables → locals → resources → outputs** pattern you'll use in every lesson from now on, and it's exactly the interface of a module (lesson 10).

---

## Part 1: AWS

Work in `lessons/03-configurable/aws/`. You start from your Lesson 02 code and **refactor** it: the shop should behave the same as before, but driven by variables.

```bash
cp ../../02-storefront/aws/*.tf lessons/03-configurable/aws/   # adjust the paths to where you are
```

> 💡 **Only if `terraform init` fails with `tls: bad record MAC`** (download problem), reuse Lesson 02's providers:
> ```bash
> cp ../../02-storefront/aws/.terraform.lock.hcl lessons/03-configurable/aws/   # optional, see below
> terraform init -plugin-dir=../../02-storefront/aws/.terraform/providers
> ```
> Copying the lock file is **optional**. It helps here for two reasons:
> - It pins the **same versions** that are already on disk. Without it, `init` picks the newest version allowed by `~> 6.0`, which may not be in Lesson 02's folder.
> - It keeps the **complete checksums** for all platforms. A lock file created with `-plugin-dir` only contains checksums for the files Terraform found locally.
>
> If your network works, skip both: `init` downloads the providers and writes a complete lock file itself. In real projects you don't copy lock files between configurations. Each one has its own, committed, and updated with `terraform init -upgrade`.

### Step 1: Your turn: write the code

The website files stay where they are, in `lessons/02-storefront/site`. Don't copy them.

#### `variables.tf`: new!

A variable is an **input** of your configuration. Write these five:

| Variable | Type | Default | Notes |
|---|---|---|---|
| `environment` | `string` | **none** (required) | Must be `"dev"` or `"prod"`. Add a `validation` block (see below). |
| `aws_region` | `string` | `"eu-central-1"` | |
| `aws_profile` | `string` | `"carlos-cli"` | |
| `public` | `bool` | `true` | Should the shop be publicly readable? |
| `extra_tags` | `map(string)` | `{}` | Additional tags, e.g. `{ Owner = "carlos" }` |

Give every variable a `description`. The skeleton of one:

```hcl
variable "environment" {
  description = "Which copy of the shop: dev or prod"
  type        = string
  # no default → Terraform will insist on a value

  validation {
    condition     = # TODO: true if var.environment is "dev" or "prod" (hint: the contains() function)
    error_message = "environment must be \"dev\" or \"prod\"."
  }
}
```

#### `locals.tf`: new!

Locals are **named expressions inside** your configuration. Callers can't set them. Use them for values you compute or repeat. Locals are visible in **every** file of the folder, so the file only matters for readability. Our convention: **shared** locals go into `locals.tf`; a local used by only **one** file stays at the top of that file (so `mime_types` stays in `main.tf`). Add these shared ones:

| Local | Value |
|---|---|
| `name_prefix` | `"little-gamestore-<environment>"` |
| `site_dir` | the path to `lessons/02-storefront/site`, built with `path.module` |
| `common_tags` | the 3 tags from `default_tags` in Lesson 02 (with `Lesson = "03"`) **plus** `Environment = <environment>` **plus** everything in `var.extra_tags`. Hint: `merge(map1, map2)` |

> ⚠️ Check `site_dir` in `terraform console` with `fileset(local.site_dir, "**")`. If the path is wrong, `fileset` doesn't fail: it returns an **empty set**, and you upload 0 files without any error.

#### `providers.tf`

No more hard-coded values: region, profile and `default_tags` come from `var.*` and `local.*`.

#### `main.tf`

Same resources as in Lesson 02, with these changes:

1. **Bucket name:** `"<name_prefix>-web-<pet>"`, e.g. `little-gamestore-dev-web-up-chicken`.
2. **All file paths** use `local.site_dir`.
3. **`var.public` switches public access on and off.** The public access block and the bucket policy should only exist if `var.public` is `true`. You saw the trick in the Lesson 02 theory (`count` vs `for_each`):
   ```hcl
   count = var.public ? 1 : 0
   ```
   `condition ? value_if_true : value_if_false` is a **conditional expression**. With `count = 0` the resource simply doesn't exist.

#### `outputs.tf`

| Output | Value |
|---|---|
| `bucket_name` | the bucket's name |
| `environment` | the environment |
| `website_url` | as before, **but** if the shop isn't public, the string `"(private)"`. Use a conditional expression again. |

#### `terraform.tfvars`: new!

```hcl
environment = "dev"
```
Terraform loads this file automatically.

> 🔒 Look at the `.gitignore` in the repo root: `*.tfvars` is **ignored**, because tfvars files often contain secrets. The convention is to commit a `terraform.tfvars.example` with placeholder values instead. Create one.

📚 Docs:
- https://developer.hashicorp.com/terraform/language/values/variables
- https://developer.hashicorp.com/terraform/language/values/locals
- https://developer.hashicorp.com/terraform/language/values/outputs
- https://developer.hashicorp.com/terraform/language/expressions/conditionals
- https://developer.hashicorp.com/terraform/language/functions/merge

### Step 2: Run the workflow

```bash
cd lessons/03-configurable/aws
terraform init
terraform fmt
terraform validate
terraform console     # > local.common_tags     > fileset(local.site_dir, "**")
terraform plan        # how many resources? (Lesson 02 had 12)
terraform apply
```
Open the `website_url`. The shop should look exactly like in Lesson 02. Check the tags on the bucket:
```bash
aws s3api get-bucket-tagging --bucket "$(terraform output -raw bucket_name)" --profile carlos-cli
```

### Step 3: Experiment

Do these **before** you destroy, and write down what you see.

1. **No value:** rename `terraform.tfvars` to `terraform.tfvars.off` and run `terraform plan`. What happens? Rename it back.
2. **Validation:** run `terraform plan -var environment=test`. When is the error raised: before or after Terraform talks to AWS?
3. **Precedence:** with `terraform.tfvars` saying `dev`, run:
   ```bash
   TF_VAR_environment=prod terraform plan     # which environment wins?
   terraform plan -var environment=prod       # and now?
   ```
   Look at the bucket name in the plan. What would happen to the **existing** dev bucket if you applied this? Don't apply.
4. **Switch it off:** run `terraform apply -var public=false`. How many resources are destroyed? Open the URL again. What does the output say now? Then `terraform apply` again to switch it back on.
5. **Extra tags:** run `terraform plan -var 'extra_tags={ Owner = "carlos" }'`. Which resources change, and why so many? (Hint: `default_tags`.)

### Step 4: 🧹 Destroy

```bash
terraform destroy
```

**When you're done, tell me "check lesson" and send your answers to the experiments.** Then you get the theory and exam corner (below).

### 🔎 Experiment results

| # | Result | Why |
|---|---|---|
| 1 | Terraform **asks** for `environment` and shows its `description` | No default = required. In CI (`-input=false`) it fails with `No value for required variable` instead. |
| 2 | `Invalid value for variable` | Validation runs during `plan`, **before** any provider talks to AWS. Bad input never reaches the cloud. |
| 3 | `TF_VAR_environment=prod` → still **dev**. `-var environment=prod` → **prod** | Env vars are the weakest source after defaults; `terraform.tfvars` beats them, `-var` beats everything. Applying prod would show **11 to add, 11 to destroy**: the bucket name changes, which forces replacement, so the **dev shop would be deleted**. One state = one copy of the infrastructure. |
| 4 | `-var make_public=false` → **2 to destroy** (policy + public access block), `website_url = "private"` | `count = 0` removes exactly the resources it's on; everything else is untouched. |
| 5 | `extra_tags` → **8 to change** (bucket + 7 objects) | `default_tags` applies to every resource that supports tags. Public access block, policy and website configuration don't, so they don't change. |

### 🧠 Theory: what you just used

**Variables, locals, outputs**

| | Variable | Local | Output |
|---|---|---|---|
| Purpose | **input** from outside | named expression **inside** | **result** for the outside |
| Set by | the caller (tfvars, `-var`, env, module call) | only the code | the code |
| Referenced as | `var.x` | `local.x` | `module.m.x` (from a parent), shown after `apply` |
| Module analogy (lesson 10) | function parameters | local variables | return values |

**Variable block arguments:** `type`, `default` (none → required), `description`, `validation`, `sensitive`, `nullable`.

**Types**
- Primitive: `string`, `number`, `bool`
- Collections (all elements the same type): `list(string)`, `set(string)`, `map(string)`
- Structural: `object({ name = string, size = number })`, `tuple([string, number])`
- `any`: let Terraform infer. Avoid it for inputs; types are free documentation and validation.

Terraform converts where it safely can: `"true"` → `true`, `"5"` → `5`. An invalid conversion fails at `plan`.

**Where values come from: precedence** (later wins)

```
1. default in the variable block                  (weakest)
2. environment variables  TF_VAR_<name>
3. terraform.tfvars
4. terraform.tfvars.json
5. *.auto.tfvars / *.auto.tfvars.json             (alphabetical order)
6. -var and -var-file on the command line         (in the order given; strongest)
```
Nothing set and no default → interactive prompt, or an error with `-input=false`.

Auto-loaded files: only `terraform.tfvars(.json)` and `*.auto.tfvars(.json)`. Any other name, e.g. `prod.tfvars`, needs `-var-file=prod.tfvars`.

**Validation**

```hcl
validation {
  condition     = contains(["dev", "prod"], var.environment)
  error_message = "environment must be \"dev\" or \"prod\"."
}
```
- Runs during `plan` before providers are called. You can have several `validation` blocks per variable.
- Typical functions in conditions: `contains`, `length`, `can(regex(...))`, `alltrue([for ...])`.

**Sensitive values:** `sensitive = true` on a variable or output hides the value in CLI output (`(sensitive value)`). It's still stored **in plain text in state**. An output that uses a sensitive variable must itself be marked sensitive, or `plan` fails.

**Conditional expression + `count`**

```hcl
count = var.make_public ? 1 : 0
```
- `condition ? true_value : false_value`: both values must have compatible types.
- A resource with `count` becomes a **list**: `aws_s3_bucket_policy.public_read[0]`. Referencing `aws_s3_bucket_policy.public_read.id` without an index fails.
- If `count` can be `0`, `[0]` fails at plan time. Use `one(aws_s3_bucket_policy.public_read[*].id)` (gives `null` for 0 instances) or a conditional.

**`default_tags` and `merge`**
- `default_tags` in the provider applies to every taggable resource. The resulting tags are visible as `tags_all`. Resource-level `tags` override default tags with the same key.
- `merge(a, b)`: for duplicate keys, the **last** map wins. With `merge(var.extra_tags, local.common_tags)` the mandatory tags can't be overwritten.

**Why one configuration ≠ two environments (yet).** A configuration plus **one state** describes **one** copy of the infrastructure. Changing `environment` doesn't create a second shop; it **replaces** the first one. For dev and prod side by side you need separate state: separate directories, workspaces or backends (lesson 13).

**tfvars and git:** `*.tfvars` is ignored because tfvars files often contain secrets. Commit a `terraform.tfvars.example` with the keys and placeholder values.

### 📝 Exam corner

1. `TF_VAR_region=us-east-1` is set, `terraform.tfvars` contains `region = "eu-west-1"` and `dev.auto.tfvars` contains `region = "eu-central-1"`. You run `terraform apply`. Which region is used?
2. Same setup, but you run `terraform apply -var region=ap-south-1`. Which region?
3. A variable has no default, and your CI runs `terraform plan -input=false` without a value for it. What happens?
4. What's the difference between a local value and an input variable?
5. A file is called `prod.tfvars`. Is it loaded automatically? If not, how do you use it?
6. `variable "db_password" { sensitive = true }`. Is the value encrypted in the state file?
7. `aws_s3_bucket_policy.public_read` has `count = 1`. Write the reference to its `id`.
8. Which of these values is **not** a valid `map(string)`? a) `{}` b) `{ a = "1" }` c) `{ a = ["1"] }`

<details><summary>Answers</summary>

1. `eu-central-1`. `*.auto.tfvars` beats `terraform.tfvars`, which beats `TF_VAR_*`.
2. `ap-south-1`. `-var` on the command line beats every file and environment variable.
3. It fails with "No value for required variable". Without `-input=false` it would prompt.
4. A variable is an input that callers set (tfvars, `-var`, env, module arguments). A local is a named expression inside the module that callers can't set.
5. No. Only `terraform.tfvars(.json)` and `*.auto.tfvars(.json)` are auto-loaded. Use `terraform plan -var-file=prod.tfvars`.
6. No. `sensitive` only hides it in CLI output. Protect the state itself (remote backend with encryption and access control, lesson 6).
7. `aws_s3_bucket_policy.public_read[0].id`
8. c). Its value is a list, not a string.

</details>

### 🧪 Challenge (optional)

1. Create `prod.tfvars` with `environment = "prod"` and `make_public = false`. Run `terraform plan -var-file=prod.tfvars` (don't apply). Read the plan: what would happen to your dev shop?
2. Add a **second** validation block to `extra_tags` that rejects the key `Environment`, so nobody can try to override it. (Hint: `keys()`, `contains()` and `!`.) Test it with `terraform plan -var 'extra_tags={ Environment = "x" }'`.
3. Run `git status`: `prod.tfvars` doesn't show up, because `*.tfvars` is ignored. Is there anything secret in it? Should it be committed (as `prod.tfvars.example`, or by changing `.gitignore`)? And what would you do with a value like a database password: tfvars file, `TF_VAR_` environment variable, or something else?

---

## Part 2: STACKIT

*(Next session.)*
