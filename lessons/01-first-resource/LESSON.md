# Lesson 01: Setup & First Resource 🪣

## 🎯 Mission

The Little Gamestore needs somewhere to keep its brand assets. Your first job is to create a **storage bucket** and upload the shop's **logo** into it, using Terraform only (no clicking in the console).

By the end of this lesson you'll have:
- working credentials for AWS
- a bucket with a globally unique name
- `logo.svg` stored in that bucket
- a full `init → plan → apply → destroy` cycle done

---

## Part 1: AWS

### Step 0: Create AWS access (one time)

For learning, use a dedicated IAM user. Don't use your root account.

1. Sign in to the AWS console as root or as an admin.
2. **IAM → Users → Create user** → name: `carlos-cli`.
3. Permissions: **Attach policies directly** → `AdministratorAccess`.
   *(Broad, but fine for a personal learning account. In real projects you'd use least privilege.)*
4. Open the user → **Security credentials → Create access key** → use case "Command Line Interface (CLI)".
5. In your terminal:
   ```bash
   aws configure --profile carlos-cli
   # Access key ID:      <paste>
   # Secret access key:  <paste>
   # Default region:     eu-central-1
   # Output format:      json
   ```
6. Check that it works:
   ```bash
   aws sts get-caller-identity --profile carlos-cli
   ```
   You should see the ARN `arn:aws:iam::<account-id>:user/carlos-cli`.

> 💸 **Recommended:** go to **Billing → Budgets → Create budget → "Zero spend budget"**. AWS will email you as soon as anything costs money.

> 🔐 Never put access keys in `.tf` files. Terraform will read the `carlos-cli` profile.

### Step 1: Your turn: write the code

Work in `lessons/01-first-resource/aws/`. Create **three files** (Terraform reads every `*.tf` file in the folder, so the file names are only a convention):

#### `versions.tf`: which Terraform and which providers

You need **two providers**:
- `hashicorp/aws` with a version constraint allowing any `6.x`
- `hashicorp/random`: we'll use it to make the bucket name unique

Also require Terraform `>= 1.10`.

```hcl
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    # TODO: add the random provider (source "hashicorp/random", version "~> 3.6")
  }
}
```

#### `providers.tf`: configure AWS

```hcl
provider "aws" {
  region  = # TODO: eu-central-1
  profile = # TODO: your CLI profile ("carlos-cli")

  default_tags {
    tags = {
      Project   = "the-little-gamestore"
      ManagedBy = "terraform"
      Lesson    = "01"
    }
  }
}
```

#### `main.tf`: the actual resources

Build these three resources yourself. Use the Terraform Registry docs (links below) to find the arguments.

| # | Resource type | Local name | What it should do |
|---|---------------|-----------|--------------------|
| 1 | `random_pet` | `suffix` | Generate a fun 2-word suffix (e.g. `happy-panda`). Hint: `length` |
| 2 | `aws_s3_bucket` | `assets` | Bucket name `little-gamestore-assets-<suffix>` |
| 3 | `aws_s3_object` | `logo` | Upload `assets/logo.svg` into the bucket under key `brand/logo.svg`, with `content_type = "image/svg+xml"` |

Hints:
- To reference another resource's attribute: `<TYPE>.<NAME>.<ATTRIBUTE>`, e.g. `random_pet.suffix.id`
- To build a string, use interpolation: `"little-gamestore-assets-${...}"`
- To point at a local file: `"${path.module}/assets/logo.svg"`
- Bonus: make the object re-upload when the file changes, using `etag = filemd5(...)`

📚 Docs:
- https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/pet
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_object

### Step 2: Run the workflow

```bash
cd lessons/01-first-resource/aws
terraform init       # look at what it downloads, and at the new .terraform.lock.hcl
terraform fmt        # did it change anything?
terraform validate
terraform plan       # how many resources "to add"?
terraform apply
```

Then check your work:
```bash
terraform state list
terraform show
aws s3 ls --profile carlos-cli
aws s3 ls s3://<your-bucket-name>/brand/ --profile carlos-cli
```

### Step 3: Experiment (5 min, this is where you learn)

1. Edit `logo.svg` (change a color), then run `terraform plan`. What does Terraform want to do? With `etag` and without it?
2. Change the `Lesson` tag to `"01-test"` and run `plan`. Notice the `~` (update in-place).
3. Change `length` on `random_pet` and run `plan`. Notice `-/+` (replace). Why does the **bucket** get replaced too?

### Step 4: 🧹 Destroy

```bash
terraform destroy
```

> ❓ If destroy fails with `BucketNotEmpty`, think about why. (Hint: did Terraform create everything inside the bucket?) Look up the bucket argument `force_destroy`.

**When you're done, tell me and paste your `main.tf`, and I'll review it.** After that you get the theory and exam corner for this part.

### 🧠 Theory: what you just used

**The core workflow**

| Command | What it does |
|---|---|
| `init` | Downloads providers into `.terraform/`, writes `.terraform.lock.hcl`, sets up the backend. Run it first, and again after adding providers or modules. |
| `validate` | Checks syntax and internal consistency. Offline: it doesn't contact AWS. |
| `plan` | Refreshes state from the real world, compares it with your code, shows the difference. |
| `apply` | Runs a plan (or a saved one: `plan -out=tfplan` → `apply tfplan`). |
| `destroy` | Deletes everything tracked in state, in reverse dependency order. |
| `fmt` | Rewrites files in the standard style. `fmt -check` is for CI. |

**Plan symbols**

| Symbol | Meaning | You saw it when… |
|---|---|---|
| `+` | create | first apply |
| `~` | update in-place | logo content (etag) changed; tag changed |
| `-/+` | destroy, then create (replace) | `length` changed → `# forces replacement` |
| `-` | destroy | `terraform destroy` |
| `<=` | read (data source) | lesson 4 |

**Providers.** These are plugins that translate HCL into API calls. `required_providers` says *which* providers and versions you need (`source` = `namespace/name` on the registry). The `provider` block *configures* one, with things like region, credentials and default tags. `~> 6.0` means `>= 6.0, < 7.0`, and `~> 3.6.1` would mean `>= 3.6.1, < 3.7.0`.

**The lock file** (`.terraform.lock.hcl`) records the exact provider versions and their checksums. **Commit it** so everyone gets the same versions. Run `terraform init -upgrade` to move to newer versions that the constraints allow.

**State** (`terraform.tfstate`) is Terraform's memory: it maps `aws_s3_bucket.assets` to the real bucket `little-gamestore-assets-coherent-garfish`. Without it, Terraform doesn't know what it owns. It's stored in plain text and can contain secrets, so **never commit it**. Lesson 6 moves it to a remote backend.

**Dependencies.** Referencing another resource (`aws_s3_bucket.assets.id`) creates an **implicit dependency**: Terraform builds a graph, creates things in dependency order, runs independent ones in parallel, and destroys in reverse. `depends_on` (explicit) is only for hidden dependencies that Terraform can't see in your code.

**`path.module`** is the folder of the current module. Use it for every local file path, so the code works no matter where `terraform` is run from.

### 📝 Exam corner

1. You add a new provider to `required_providers`. What must you run before `plan` works?
2. Which command checks configuration syntax **without** accessing any remote API?
3. A teammate's `apply` installed AWS provider 6.20 while you got 6.14. Which file prevents this, and should it be committed?
4. What does the version constraint `~> 1.4.0` allow?
5. True or false: `terraform destroy` requires the state file to know what to delete.
6. In a plan you see `-/+ resource "aws_s3_bucket" "assets"` with `# forces replacement` next to `bucket`. What will happen to the files inside the bucket?

<details><summary>Answers</summary>

1. `terraform init` (it downloads the new provider).
2. `terraform validate`.
3. `.terraform.lock.hcl`, and yes, commit it.
4. `>= 1.4.0` and `< 1.5.0` (only the rightmost number may increase).
5. True. Terraform only manages what is recorded in state.
6. The old bucket is deleted and a new empty one is created. Data not managed by Terraform is lost (and the delete fails if the bucket isn't empty, unless `force_destroy = true`).

</details>

### 🧪 Challenge (optional)

Upload a second file, `assets/welcome.txt` with the text "Welcome to The Little Gamestore!", under the key `brand/welcome.txt`. Then make the `random_pet` use `separator = "_"`, run `plan` and then `apply`. Why does `plan` look fine, but `apply` fails? (Hints: S3 bucket naming rules, and *when* is the pet name known?) Set the separator back afterwards.

---

## Part 2: STACKIT

Same mission: a bucket containing the logo, this time on STACKIT.

There's one twist: the STACKIT provider can create buckets and S3 credentials, but it **can't upload files**. STACKIT Object Storage speaks the S3 protocol, though, so you'll point the **AWS provider at STACKIT's endpoint** and upload with `aws_s3_object` like before. That means two providers working together in one config.

```
stackit provider ──► bucket ─────────────────────┐
                 └─► credentials group ─► credential (access key + secret)
                                                  │
aws provider (alias "stackit") ◄──────────────────┘ uses the key
   └─► aws_s3_object.logo ──► uploads into the STACKIT bucket
```

### Step 0: Create STACKIT access (one time)

1. In the [STACKIT Portal](https://portal.stackit.cloud), open your project and copy the **project ID** (a UUID) from the project overview.
2. **IAM / Service Accounts → Create service account**, named `terraform`.
3. Give it a role on the project. **Editor** is fine for learning.
4. Open the service account → **Service account keys → Create key** → let STACKIT generate the key pair → download the **JSON** file.
5. Store it **outside the repo**:
   ```bash
   mkdir -p ~/.stackit && chmod 700 ~/.stackit
   mv ~/Downloads/<downloaded-key>.json ~/.stackit/sa-key.json
   chmod 600 ~/.stackit/sa-key.json
   ```
6. Tell the provider where the key is, the same way AWS reads a profile instead of keys in code. Add this to `~/.zshrc`, then open a new terminal:
   ```bash
   export STACKIT_SERVICE_ACCOUNT_KEY_PATH="$HOME/.stackit/sa-key.json"
   ```

> 💸 Object storage is billed per GB. A 668-byte logo costs practically nothing, but still `destroy` at the end.

### Step 1: Your turn: write the code

Work in `lessons/01-first-resource/stackit/`. Copy `assets/` from the AWS folder:
```bash
cp -r ../aws/assets .
```

#### `versions.tf`

You need **three** providers now: `stackitcloud/stackit`, `hashicorp/aws` and `hashicorp/random`.

```hcl
terraform {
  required_version = ">= 1.10"

  required_providers {
    stackit = {
      source  = "stackitcloud/stackit"
      version = # TODO: see the question below
    }
    # TODO: aws (~> 6.0) and random (~> 3.6), as before
  }
}
```

> ❓ The STACKIT provider is at **v0.123.0** and is still `0.x`, which means minor versions *may* contain breaking changes. Which constraint keeps you on 0.123.x patches only? And which allows 0.124, 0.125…? (Remember the exam question about the upper bound of `~>`.)

#### `providers.tf`

```hcl
provider "stackit" {
  default_region = # TODO: "eu01"
  # No key path here: the provider reads STACKIT_SERVICE_ACCOUNT_KEY_PATH
}

# The AWS provider, but talking to STACKIT instead of AWS.
# "alias" gives this configuration a name, so resources must opt in
# with: provider = aws.stackit
provider "aws" {
  alias  = "stackit"
  region = "eu01"

  # NOT the service account key, and no secret pasted here: these are
  # references to the S3 key that Terraform creates in main.tf.
  # The values end up in terraform.tfstate, never in git.
  access_key = # TODO: reference the access_key attribute of your credential resource
  secret_key = # TODO: reference the secret_access_key attribute of your credential resource

  endpoints {
    s3 = "https://object.storage.eu01.onstackit.cloud"
  }

  # Each skip_* turns off ONE automatic AWS startup check that would fail
  # against STACKIT. Nothing is "allowed": STACKIT still checks the key on every request.
  s3_use_path_style           = true # URLs as endpoint/bucket/key
  skip_credentials_validation = true # no AWS STS to verify the key
  skip_region_validation      = true # "eu01" is not an AWS region name
  skip_requesting_account_id  = true # there is no AWS account ID
  skip_metadata_api_check     = true # don't look for EC2 instance credentials
}
```

> 🔑 **Two different credentials:** the *service account key* (`~/.stackit/sa-key.json`) lets the `stackit` provider call the STACKIT API. The *S3 key* is created by Terraform and lets the `aws` provider upload files.

#### `main.tf`

| # | Resource type | Local name | What it should do |
|---|---------------|-----------|--------------------|
| 1 | `random_pet` | `suffix` | 2-word suffix, as before |
| 2 | `stackit_objectstorage_bucket` | `assets` | Bucket `little-gamestore-assets-<suffix>` in your project |
| 3 | `stackit_objectstorage_credentials_group` | `uploader` | A group named `little-gamestore-uploader` |
| 4 | `stackit_objectstorage_credential` | `uploader` | A key pair in that group |
| 5 | `aws_s3_object` | `logo` | Upload the logo to `brand/logo.svg`. Use **`provider = aws.stackit`** |
| 6 | `aws_s3_object` | `welcome` | Same for `welcome.txt` |

Hints:
- Every STACKIT resource needs `project_id`. Paste your UUID for now; lesson 3 turns it into a variable. (A project ID isn't a secret, so it's OK in git.)
- The credential needs `credentials_group_id`. Find the right attribute on the credentials group in the docs.
- `aws_s3_object.bucket` should reference the **name** of the STACKIT bucket.

📚 Docs:
- https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs
- https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/objectstorage_bucket
- https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/objectstorage_credentials_group
- https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/objectstorage_credential

### Step 2: Run the workflow

```bash
cd lessons/01-first-resource/stackit
terraform init
terraform fmt
terraform validate
# Two-step apply (see the box below for why)
terraform plan  -target=stackit_objectstorage_credential.uploader   # look at access_key / secret_access_key. What do you see?
terraform apply -target=stackit_objectstorage_credential.uploader
terraform plan                                                      # now the full plan works
terraform apply
```

> ⚠️ **Why two steps?** During the first `plan`, the S3 key doesn't exist yet, so `aws.stackit` gets **unknown** credentials and falls back to searching `~/.aws` (env vars, the `default` profile…). Depending on your AWS setup, you'll see `No valid credential sources found` or an expired-login error. `-target` creates only the credential first. After that, the key is known and the provider is configured correctly. Use `-target` only in exceptional cases, and lesson 11 shows the proper fix: two configurations connected through remote state.

Then check your work:
```bash
terraform state list
terraform state show stackit_objectstorage_bucket.assets   # find url_path_style

# Browse STACKIT with the AWS CLI (re-run the script after each apply that creates a new key)
../../../scripts/stackit-s3-profile.sh .
aws s3 ls --profile stackit
aws s3 ls s3://<your-bucket-name>/brand/ --profile stackit
```
Open `<url_path_style>/brand/logo.svg` in the browser. Do you see the logo, or an error? Why?

> 🛠 **Troubleshooting**
> - `InvalidAccessKeyId` / `403` on the upload during the first apply: a new key can take a few seconds to become active. Run `terraform apply` again, and Terraform continues where it stopped (you know this from the AWS challenge).
> - Errors mentioning **checksum** or `x-amz-checksum`: newer AWS SDKs send checksums that some S3-compatible services reject. Run `export AWS_REQUEST_CHECKSUM_CALCULATION=when_required AWS_RESPONSE_CHECKSUM_VALIDATION=when_required` and apply again.

### 📎 Excursus: how `scripts/stackit-s3-profile.sh` works

Working with AWS and STACKIT side by side is easier with a dedicated AWS CLI profile, so you can just switch `--profile carlos-cli` / `--profile stackit`. The script builds that profile from the S3 key in Terraform state.

<details><summary>Step-by-step explanation</summary>

#### 1. Header and safety settings
```bash
#!/usr/bin/env bash
set -euo pipefail
```
- **`#!/usr/bin/env bash`** (the "shebang") tells macOS to run the file with **bash**, so `scripts/stackit-s3-profile.sh` runs directly. `chmod +x` made it executable.
- **`set -euo pipefail`** makes the script stop at the first problem instead of carrying on with bad data:
  - `-e`: stop if any command fails
  - `-u`: stop if an unset variable is used (catches typos)
  - `-o pipefail`: in `a | b`, fail if **`a`** fails too, not only `b`. Without it, a failing `terraform show` would go unnoticed because `jq` still "succeeds".

#### 2. Arguments with defaults
```bash
DIR="${1:-.}"
ADDR="${2:-stackit_objectstorage_credential.uploader}"
PROFILE="stackit"
```
- `$1` and `$2` are the first and second arguments passed to the script.
- `${1:-.}` means "use `$1`, or `.` (the current folder) if it's empty".
- In Python: `dir = sys.argv[1] if len(sys.argv) > 1 else "."`

#### 3. Read the credential from Terraform state
```bash
values=$(terraform -chdir="$DIR" show -json |
  jq -r --arg a "$ADDR" '.values.root_module.resources[]? | select(.address == $a) | .values')
```
1. **`terraform -chdir="$DIR" show -json`** runs Terraform as if you had `cd`'d into `DIR`, and prints the whole state as JSON, **including sensitive values** (`-json` doesn't hide them).
2. **`|`** passes the JSON on to **`jq`**, a command-line tool for querying JSON.
3. **The `jq` filter**, read left to right:
   - `.values.root_module.resources[]?` goes through every resource in state. `?` means "don't fail if the list is missing" (empty state).
   - `select(.address == $a)` keeps only the resource with that address. `--arg a "$ADDR"` passes the bash variable into jq as `$a`.
   - `.values` returns that resource's attributes (`access_key`, `secret_access_key`, …).

`$( ... )` captures the output into the variable `values`. The state JSON looks roughly like this:
```json
{ "values": { "root_module": { "resources": [
  { "address": "random_pet.suffix", "values": { "id": "discrete-moth" } },
  { "address": "stackit_objectstorage_credential.uploader",
    "values": { "access_key": "ABC…", "secret_access_key": "xyz…" } }
]}}}
```

#### 4. Stop with a clear message if nothing was found
```bash
if [ -z "$values" ]; then
  echo "❌ $ADDR not found in the state of '$DIR'. Did you run terraform apply?" >&2
  exit 1
fi
```
- `-z` means "is the string empty?". It's empty after `destroy`, or with a wrong folder or address.
- `>&2` writes the message to **stderr**, the error channel.
- `exit 1` ends the script with a failure code (0 means success).

#### 5. Write the profile
```bash
aws configure set aws_access_key_id     "$(jq -r .access_key        <<<"$values")" --profile "$PROFILE"
aws configure set aws_secret_access_key "$(jq -r .secret_access_key <<<"$values")" --profile "$PROFILE"
aws configure set region                       eu01                                         --profile "$PROFILE"
aws configure set endpoint_url                 https://object.storage.eu01.onstackit.cloud --profile "$PROFILE"
aws configure set s3.addressing_style          path                                         --profile "$PROFILE"
aws configure set request_checksum_calculation when_required                                --profile "$PROFILE"
aws configure set response_checksum_validation when_required                                --profile "$PROFILE"
```
- **`aws configure set <key> <value> --profile stackit`** writes one setting without asking any questions. It creates the profile if needed and **overwrites** old values, so re-running the script is safe.
- **`<<<"$values"`** (a "here-string") feeds the variable into `jq` as input, like `echo "$values" | jq …`.
- `jq -r .access_key` takes one field. `-r` means "raw", without quotes.
- **Where things end up:** the two keys go to `~/.aws/credentials` (secrets, outside the repo). Everything else goes to `~/.aws/config` under `[profile stackit]`.

Each setting matches part of your `aws.stackit` provider block:

| CLI setting | Terraform provider equivalent |
|---|---|
| `endpoint_url` | `endpoints { s3 = … }` |
| `region eu01` | `region = "eu01"` |
| `s3.addressing_style path` | `s3_use_path_style = true` |
| `*_checksum_* when_required` | the env vars from the troubleshooting box |

#### 6. Print a success message
```bash
echo "✅ Profile '$PROFILE' updated from $ADDR in '$DIR'"
```

#### About quoting
Almost every variable is written as `"$VAR"`, with quotes. Without them, bash splits values at spaces, so a folder like `my lessons/01` would become two arguments. Quoting variables is a good habit in bash.

> 🐍 **Python exercise:** write the same script in Python (`subprocess.run` for the commands, `json.loads` instead of `jq`).

</details>

### Step 3: Experiment

1. Run `terraform output`. Nothing appears yet, and lesson 3 fixes that. Instead, run `terraform state show stackit_objectstorage_credential.uploader`. Is the secret hidden? Now open `terraform.tfstate` in the editor and search for `secret_access_key`. What does this tell you about state files?
2. Remove `provider = aws.stackit` from the logo object and run `plan`. What happens, and which AWS would it upload to?

### Step 4: 🧹 Destroy

```bash
terraform destroy
```

After destroying, check that the S3 key is gone too:
```bash
aws s3 ls --profile stackit   # should now fail: the key was deleted together with everything else
```

### 🧠 Theory: what you just used

**Multiple provider configurations (`alias`)**

| | Default configuration | Aliased configuration |
|---|---|---|
| Block | `provider "aws" { … }` | `provider "aws" { alias = "stackit" … }` |
| Address | `aws` | `aws.stackit` |
| Used by | every `aws_*` resource **automatically** | only resources with `provider = aws.stackit` |

- An alias is **never** chosen automatically. If a resource has no `provider =`, it uses the default configuration.
- If no default block exists, Terraform uses an **empty** default configuration. That's the `on <empty> line 0` from Experiment 2.
- Typical uses: several regions (`aws.us_east_1` for CloudFront certificates), several accounts, or, as here, an S3-compatible service.
- Modules receive aliased providers via `providers = { aws = aws.stackit }` (lesson 10).

**Provider configuration and unknown values**
- Terraform must **configure every provider during `plan`**. A provider block that references a resource created in the same run gets *(known after apply)*, and the provider can't start properly.
- `depends_on` doesn't help: it only changes the **order** of operations, and it can't make an unknown value known. (Provider blocks don't accept `depends_on` anyway.)
- Workarounds: `-target` for exceptional cases. The proper fix is to split into two configurations (lesson 11).

**`-target`**: limits `plan`/`apply` to the named resources and their dependencies. Terraform warns every time you use it, because it's only meant for recovering from errors and special cases, not for regular work.

**Sensitive values**: `sensitive` attributes are shown as `(sensitive value)` in `plan`/`state show`, but they're stored **in plain text** in state and visible in `terraform show -json`. Protect the state, not only the output.

**`id` vs specific attributes**: `id` is Terraform's internal identifier. Many providers build it from several parts, for example `project_id,region,credentials_group_id`. Always check the docs for the attribute the next resource actually needs.

**Versioning `0.x` providers**: in `0.x`, minor releases may break things. `~> 0.123.0` gives patches only, `~> 0.123` allows `< 1.0`.

**Control plane vs data plane**: the STACKIT provider manages the *service* (bucket, keys). The *data* (files) goes through the S3 protocol, so you use any S3 client, here the AWS provider. The same pattern shows up again for Kubernetes and Postgres.

### 📝 Exam corner

1. A configuration has `provider "aws" { region = "eu-central-1" }` and `provider "aws" { alias = "us"  region = "us-east-1" }`. A resource `aws_instance.web` has no `provider` argument. In which region is it created?
2. How does a resource select the aliased configuration from question 1?
3. True or false: adding `depends_on` to a provider block lets it use attributes of resources created in the same run.
4. Which command limits an apply to one resource and its dependencies? Should you use it regularly?
5. An attribute is marked `sensitive`. Is it encrypted in the state file?
6. You write `version = "~> 0.123.0"`. Is 0.124.0 allowed? Is 0.123.7?

<details><summary>Answers</summary>

1. `eu-central-1`. Resources without `provider` use the default (unaliased) configuration.
2. `provider = aws.us` (no quotes: it's a reference, not a string).
3. False. Provider blocks don't support `depends_on`, and ordering can't make an unknown value known during `plan`.
4. `terraform apply -target=<address>`. No, only in exceptional cases. Terraform warns about it.
5. No. Sensitive values are only hidden in CLI output and stored in plain text in state, so protect the state (remote backend with encryption and access control, lesson 6).
6. 0.124.0: no. 0.123.7: yes. Only the last number written may increase.

</details>

### 🧪 Challenge (optional)

Add a third object, `brand/prices.json`, whose content is written directly in HCL instead of coming from a file: use the `content` argument together with `jsonencode({ ... })`, and list two games with prices. Then download it with `aws s3 cp s3://<bucket>/brand/prices.json - --profile stackit` (the `-` prints to the terminal). Why don't you need `etag` here?
