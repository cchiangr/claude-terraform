# Lesson 02: The Storefront 🏪

## 🎯 Mission

The Little Gamestore opens its doors. Customers need a **public web page** that shows this week's games. You'll host the storefront as a **static website** directly from a bucket. There's no server to manage, and it costs almost nothing.

The website files are ready in `site/` (HTML, CSS, logo and three game covers). Your job is the infrastructure:
- a bucket that is **deliberately public**, while everything else stays private
- website hosting with a start page and a "Game Over" error page
- uploading **all files with one resource block**, whether there are 7 files or 700
- printing the shop's URL at the end of `apply`

```
site/                         bucket (public read)
├── index.html          ──►   index.html        ◄── http://<bucket>.s3-website.eu-central-1.amazonaws.com
├── error.html          ──►   error.html
├── css/style.css       ──►   css/style.css
└── images/*.svg        ──►   images/*.svg
```

---

## Part 1: AWS

Work in `lessons/02-storefront/aws/`. The site files live one level up in `../site`, because both AWS and STACKIT will use them.

### Step 1: Your turn: write the code

#### `versions.tf` and `providers.tf`

The same as in Lesson 01 (aws `~> 6.0`, random `~> 3.6`, profile `carlos-cli`). Change the `Lesson` tag to `"02"`.

> 💡 Copying is fine here. Notice that you're duplicating code between lessons. Lesson 10 (modules) is about avoiding exactly that.

#### `main.tf`

A public website on S3 needs **six** resources. Since AWS provider v4, every bucket feature has its own resource instead of one big `aws_s3_bucket` block.

| # | Resource type | Local name | What it should do |
|---|---------------|-----------|--------------------|
| 1 | `random_pet` | `suffix` | As before |
| 2 | `aws_s3_bucket` | `storefront` | Bucket `little-gamestore-web-<suffix>` |
| 3 | `aws_s3_bucket_public_access_block` | `storefront` | Allow a public **policy** but keep blocking ACLs (see below) |
| 4 | `aws_s3_bucket_website_configuration` | `storefront` | Index document `index.html`, error document `error.html` |
| 5 | `aws_s3_bucket_policy` | `public_read` | Allow everyone to read (`s3:GetObject`) all objects |
| 6 | `aws_s3_object` | `site` | **One block** that uploads every file in `../site` |

**#3: public access block.** By default, AWS blocks all public access to new buckets. You open only what you need:

| Argument | Value | Meaning |
|---|---|---|
| `block_public_acls` | `true` | still block old-style ACL permissions |
| `ignore_public_acls` | `true` | ditto |
| `block_public_policy` | `false` | **allow** attaching a public bucket policy |
| `restrict_public_buckets` | `false` | **allow** public access through that policy |

**#5: the bucket policy.** Policies are JSON. Instead of writing a JSON string by hand, use `jsonencode()` and write HCL. Fill in the TODOs:

```hcl
resource "aws_s3_bucket_policy" "public_read" {
  bucket = # TODO

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PublicReadGetObject"
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = # TODO: "<bucket ARN>/*"  (hint: the bucket's arn attribute + interpolation)
    }]
  })

  # TODO: think about this, see the ⚠️ box below
}
```

> ⚠️ **A hidden dependency.** The policy can only be attached **after** the public access block allows it. Otherwise AWS answers `AccessDenied`. But nothing in the policy *references* the public access block, so Terraform doesn't know about the order and may run both at the same time.
> This is the case `depends_on` is made for (remember Lesson 01: "only for **hidden** dependencies"). Add it.

**#6: all files in one block.** This is the core of the lesson. Use `for_each` with `fileset()`:

```hcl
resource "aws_s3_object" "site" {
  for_each = fileset("${path.module}/../site", "**")   # every file, in all subfolders

  bucket = # TODO
  key    = each.value                                  # e.g. "css/style.css"
  source = # TODO: full path of the file (path.module + ../site + each.value)
  etag   = # TODO: filemd5 of the same path

  content_type = # TODO: look up the file extension in local.mime_types (see below)
}
```

`for_each` creates **one instance per element**. Inside the block, `each.value` is the current element. For a set, `each.key` is the same as `each.value`.

**MIME types.** Browsers need the right `Content-Type`, otherwise they download `index.html` instead of showing it. Add this block to `main.tf` (`locals` are covered properly in Lesson 03):

```hcl
locals {
  mime_types = {
    ".html" = "text/html"
    ".css"  = "text/css"
    ".svg"  = "image/svg+xml"
    ".png"  = "image/png"
    ".jpg"  = "image/jpeg"
    ".js"   = "application/javascript"
  }
}
```

Then, in the object, get the extension with `regex("\\.[^.]+$", each.value)` and look it up with `lookup(map, key, default)`. Use `"application/octet-stream"` as the default. (How the regex works: see the [excursus at the end of Part 1](#-excursus-how-the-file-extension-regex-works).)

#### `outputs.tf`: new!

```hcl
output "website_url" {
  description = "The Little Gamestore storefront"
  value       = # TODO: "http://" + the website_endpoint attribute of the website configuration
}
```

📚 Docs:
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_website_configuration
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy
- https://developer.hashicorp.com/terraform/language/meta-arguments/for_each
- https://developer.hashicorp.com/terraform/language/functions/fileset

### Step 2: Try the functions first in `terraform console`

Before running `plan`, test your expressions interactively. This saves a lot of trial and error:

```bash
cd lessons/02-storefront/aws
terraform init
terraform console
```
```hcl
> fileset("${path.module}/../site", "**")
> regex("\\.[^.]+$", "css/style.css")
> lookup({ ".css" = "text/css" }, ".css", "application/octet-stream")
> lookup({ ".css" = "text/css" }, ".exe", "application/octet-stream")
```
Exit with `exit` or Ctrl+D. `terraform console` also comes up in the exam.

### Step 3: Run the workflow

```bash
terraform fmt
terraform validate
terraform plan      # how many resources? how are the objects named in the plan?
terraform apply
```

At the end of `apply`, Terraform prints your URL. Open it in the browser 🎉 Then try:
- `<url>/does-not-exist`: do you see "GAME OVER"?
- `terraform output` and `terraform output -raw website_url`. What's the difference?
- `terraform state list`: how are the 7 objects named?

### Step 4: Experiment

1. **Add a game:** copy `space-llama.svg` to `site/images/space-llama-2.svg` and run `plan`. How many changes? Then delete the copy again.
2. **Count vs for_each (thought experiment):** imagine the objects were created with `count = length(local.files)` and addressed by index `[0]`, `[1]`, `[2]`… What would `plan` show if you deleted the file that sits at index 0?
3. **The hidden dependency:** comment out `depends_on` in the policy, run `terraform destroy`, then `terraform apply`. Does it work? Run it 2–3 times if needed. Why is the result unpredictable? (Restore `depends_on` afterwards.)

### Step 5: 🧹 Destroy

```bash
terraform destroy
```

**When you're done, paste your `main.tf` and `outputs.tf` and your answers to the experiments, and I'll review them.** Then you get the theory and exam corner.

### 📎 Excursus: how the file-extension regex works

```hcl
content_type = lookup(local.mime_types, regex("\\.[^.]+$", each.value), "application/octet-stream")
```
`regex(pattern, string)` searches `string` for the first piece that matches `pattern` and returns that piece. Here it cuts the extension (`.css`) off the file path (`css/style.css`). `lookup` then turns the extension into a MIME type.

<details><summary>Step-by-step explanation</summary>

#### 1. Why two backslashes?
The pattern goes through **two** parsers:

| You write in HCL | HCL turns it into | The regex engine sees |
|---|---|---|
| `"\\.[^.]+$"` | `\.[^.]+$` | "a literal dot, then …" |

In an HCL string, `\` starts an escape (like `\n` or `\"`). `\\` is the escape for "one real backslash". If you write `"\.[^.]+$"`, HCL stops before the regex ever sees it, with `Invalid escape sequence: The symbol "." is not a valid escape sequence selector.`

#### 2. The pattern, piece by piece: `\.[^.]+$`

| Piece | Meaning |
|---|---|
| `\.` | A literal dot. A plain `.` in a regex means "any character", so it has to be escaped. |
| `[^.]` | A *character class*: `[...]` = "one of these characters", `^` at the start = "**not** one of these". So: any single character except a dot. Inside `[ ]` the dot is literal, so no escape is needed. |
| `+` | One or more of the previous piece. |
| `$` | End of the string. |

Read as a sentence: **"a dot, followed by one or more non-dots, right up to the end of the string."**

#### 3. Walking through `css/style.css`
```
css/style.css
         ^^^^  ← match: "." then "css" (no dots) then end of string
```
The regex engine tries every start position from the left. It finds the first dot after `style`, then `[^.]+` eats `c`, `s`, `s`, and `$` confirms it has reached the end. Result: `".css"`.

#### 4. Why it always finds the *last* dot
`[^.]+` can't step over a dot, and `$` forces the match to reach the end. So only the last dot can be the start:

```hcl
> regex("\\.[^.]+$", "backup.tar.gz")
".gz"
```
The first dot doesn't work: from `.tar` onward the next character after `tar` is a dot, which `[^.]` refuses, so the engine can't reach `$` and tries the next dot.

#### 5. Edge cases (tried in `terraform console`)

| Input | Result | Why / fix |
|---|---|---|
| `"LICENSE"` | ❌ **Error**: `pattern did not match any part of the given string` | No dot at all. `regex` *fails* when nothing matches, and that fails your whole `plan`. Wrap it: `try(regex(...), "")`. |
| `"v1.2/README"` | `".2/README"` | The dot in the folder name is the last dot, and `/` isn't a dot, so the match runs through the folder. `lookup` falls back to the default, so it's harmless here. A stricter pattern also excludes `/`: `"\\.[^./]+$"`. |
| `"Index.HTML"` | `".HTML"` | Regex is case-sensitive, and the map key is `.html`, so you get `octet-stream`. Fix: `lower(each.value)` before the regex. |

Our `site/` folder has none of these cases, so the simple version is enough. A bullet-proof version would be:
```hcl
lookup(local.mime_types, try(regex("\\.[^./]+$", lower(each.value)), ""), "application/octet-stream")
```

#### 6. What `regex` returns
- **No capture groups** (our case): the matched text as a **string**.
- **Unnamed groups** `( … )`: a **list** of the groups, e.g. `regex("(\\w+)\\.(\\w+)$", "style.css")` → `["style", "css"]`.
- **Named groups** `(?P<name> … )`: a **map**.
- `regexall(...)` returns a list of **all** matches and returns `[]` instead of failing. `length(regexall(...)) > 0` is the usual "does it match?" test.

Terraform uses Go's [RE2 syntax](https://github.com/google/re2/wiki/Syntax), so there's no look-ahead or look-behind.

#### Try it yourself
```hcl
> regex("\\.[^.]+$", "images/logo.svg")
> regex("\\.[^.]+$", "backup.tar.gz")
> regex("\\.[^.]+$", "LICENSE")
> try(regex("\\.[^.]+$", "LICENSE"), "")
> regex("(\\w+)\\.(\\w+)$", "css/style.css")
> regexall("\\.", "backup.tar.gz")
```

**Exam relevance:** you won't be asked to write regexes. What you need to know is that built-in functions exist, how to test them in `terraform console`, and that you can't write your own functions in HCL.

</details>

### 🧠 Theory: what you just used

**`for_each`: one block, many instances**
- Accepts a **map** or a **set of strings**. A list fails with `the "for_each" argument must be a map, or set of strings`. Convert it with `toset(var.list)`. (`fileset` already returns a set.)
- Inside the block: `each.key` and `each.value`. For a set they are the same; for a map, key = map key and value = map value.
- Every instance has an **address with its key**: `aws_s3_object.site["css/style.css"]`. That's what `plan` and `state list` show, and what you'd use with `-target` or `terraform state rm`.
- Elsewhere in the code, `aws_s3_object.site` is a **map of objects** keyed the same way: `aws_s3_object.site["index.html"].etag`.

**`count` vs `for_each`**

| | `count = 3` | `for_each = toset([...])` |
|---|---|---|
| Instance address | `aws_s3_object.site[0]`, `[1]`, `[2]` | `aws_s3_object.site["index.html"]`, … |
| Identity | **position** in a list | **key** (a stable name) |
| Remove the first item | every later item **shifts down one index**: `[1]` becomes `[0]`, … Terraform sees each index with different arguments and changes or replaces them all, then destroys the last index | only that one key is destroyed, nothing else changes |
| Use it for | N identical copies (3 identical VMs), or `count = var.enabled ? 1 : 0` to switch a resource on/off | anything with its own identity: files, users, buckets, subnets |

You can't use both on the same block.

So in Experiment 2 you don't just "lose one file". Deleting the file at `[0]` gives you about **6 replacements + 1 destroy**, because `key` on `aws_s3_object` forces replacement. With `for_each` the same change is **1 destroy**. In Experiment 1, adding `space-llama-2.svg` with `for_each` gives **1 to add**, and the existing 7 aren't touched.

**Functions you used.** Terraform has only built-in functions (you can't write your own in HCL). Try them all in `terraform console`.

| Function | Returns | Here |
|---|---|---|
| `fileset(dir, pattern)` | set of file paths relative to `dir` (`**` = all subfolders) | which files to upload |
| `filemd5(path)` | MD5 hash of a file | `etag`, so changed files get re-uploaded |
| `regex(pattern, string)` | the matched text (fails if nothing matches) | file extension |
| `lookup(map, key, default)` | `map[key]`, or `default` if the key is missing | MIME type |
| `jsonencode(value)` | a JSON string from an HCL value | bucket policy |

**Interpolation vs plain strings.** `"${aws_s3_bucket.storefront.arn}/*"` inserts a value into a string. `"aws_s3_bucket.storefront.arn/*"` is just text. `validate` can't tell you the difference, because both are valid strings. If the whole value is a reference, write it without quotes: `bucket = aws_s3_bucket.storefront.id`.

**Outputs**
- `output` blocks print values after `apply` and store them in state. A value that isn't known yet shows as `(known after apply)` in `plan`.
- `terraform output` prints all outputs as `name = "value"` (with quotes).
- `terraform output -raw website_url` prints **only the bare value**, without quotes or a trailing newline, for scripts: `curl "$(terraform output -raw website_url)"`. It only works for strings, numbers and bools.
- `terraform output -json` prints **JSON** (all outputs, or one by name) with their type and `sensitive` flag. Use it with `jq` for lists and maps.
- `sensitive = true` hides the value in the CLI. It's still in plain text in state.
- Outputs of a child module are how a module returns values (lesson 10).

**`depends_on` in practice (Experiment 3).** Without it, Terraform sees no link between the policy and the public access block, so it creates them **in parallel**. If the policy call reaches AWS first, `apply` **fails** with `AccessDenied`. You don't get a silently broken site; you get a failed `apply`, and running it again usually works because the block exists by then. Whether it fails depends on which API call happens to finish first, which is why the result is unpredictable. `depends_on` turns that race into a fixed order.

**S3 split resources.** Since AWS provider v4, bucket features are separate resources (`_website_configuration`, `_policy`, `_public_access_block`, `_versioning`, …), each pointing to the bucket with `bucket = aws_s3_bucket.x.id`. That's a pattern you'll see in many providers: small resources linked by IDs.

### 📝 Exam corner

1. `variable "games" { default = ["pixel-knights", "space-llama"] }` and a resource with `for_each = var.games`. What happens, and how do you fix it?
2. A resource `aws_s3_object.site` uses `for_each` over a set of file names. Write the address of the instance for `index.html`.
3. Three VMs are created with `count = length(var.names)` and `var.names = ["a", "b", "c"]`. You remove `"a"`. What does `plan` show?
4. Which command prints only the value of the output `website_url`, without quotes, so a shell script can use it? Which flag prints machine-readable JSON?
5. Can a resource block have both `count` and `for_each`?
6. A resource references `aws_s3_bucket.storefront.id`. Do you also need `depends_on = [aws_s3_bucket.storefront]`?
7. True or false: you can define your own functions in HCL.

<details><summary>Answers</summary>

1. Error: `for_each` needs a map or a set of strings, not a list. Fix: `for_each = toset(var.games)`.
2. `aws_s3_object.site["index.html"]`.
3. Index `[0]` now gets `"b"` and `[1]` gets `"c"`, so both are changed (or replaced, depending on the attribute), and `[2]` is destroyed. Not "VM a is destroyed". This is the main reason to prefer `for_each`.
4. `terraform output -raw website_url`. `terraform output -json`.
5. No. Use one or the other.
6. No. The reference is already an implicit dependency. `depends_on` is only for dependencies Terraform can't see in the code.
7. False. Only built-in functions (providers can also ship functions since Terraform 1.8, called as `provider::<name>::<function>`).

</details>

### 🧪 Challenge (optional)

Add a second output, `file_urls`, that lists the URL of **every** uploaded file, for example `"css/style.css" = "http://<endpoint>/css/style.css"`. Don't type the files by hand: use a `for` expression over `aws_s3_object.site`. (Hints: `aws_s3_object.site` is a map, so `{ for k, obj in aws_s3_object.site : k => ... }`; build the value from the website endpoint and `obj.key`.) Run `apply`, check the result with `terraform output -json file_urls`, then add an eighth file and watch the output grow without changing the code. `for` expressions are covered properly in lesson 09. Destroy afterwards.

---

## Part 2: STACKIT

*(Next session.)*
