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
Exit with `exit` or Ctrl+D. `terraform console` also comes up in the exam. (More in the [console excursus](#-excursus-terraform-console) below.)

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

### 📎 Excursus: `terraform console`

`terraform console` is a **REPL** (read–eval–print loop): you type an expression, Terraform evaluates it and prints the result. It's the quickest way to find out what an expression really does before you put it in a `.tf` file.

<details><summary>How it works and what you can do with it</summary>

#### What it loads
When it starts, the console reads:
- **your configuration** in the current folder: `local.*`, `var.*`, `path.module`, …
- **the current state**: every resource attribute Terraform knows, e.g. `aws_s3_bucket.storefront.arn`
- **variable values** from `terraform.tfvars`, `*.auto.tfvars`, `-var` and `-var-file`

It **never changes state or infrastructure**, so it's always safe to try things. It needs `terraform init` first (to load the providers).

#### What you can type

| Type this | You get | Example (Lesson 02, while deployed) |
|---|---|---|
| Plain values and functions | the result | `upper("pixel")` → `"PIXEL"` |
| `local.<name>` | a local value | `local.mime_types[".css"]` → `"text/css"` |
| `var.<name>` | a variable (lesson 03) | an error if it isn't declared |
| `<type>.<name>` | the whole resource from state | `random_pet.suffix` → `{ id = "up-chicken", length = 2, … }` |
| `<type>.<name>.<attr>` | one attribute | `aws_s3_bucket.storefront.arn` → `"arn:aws:s3:::little-gamestore-web-up-chicken"` |
| `<type>.<name>["key"]` | one `for_each` instance | `aws_s3_object.site["index.html"].content_type` → `"text/html"` |
| `type(<expr>)` | the type of a value | `type([for g in ["a"] : g])` → `tuple([string])` |

`type()` **only works in the console**, not in `.tf` files. It's handy when an error says something like "a list is not allowed here".

#### What you can't do
- **Assign anything.** There's no `x = 5`. To try out a local, put it in `main.tf` and restart the console.
- **See values before they exist.** Before the first `apply` there's no state, so resource attributes aren't available. `terraform console -plan` evaluates against a fresh plan instead, and values that are only known after apply show as `(known after apply)`.
- **Spread one expression over several lines when piping.** With `echo` or `<<'EOF'`, every line is evaluated on its own, so keep each expression on one line (and see the note on piping below).

#### Three ways to use it
```bash
# 1. Interactive: exit with "exit" or Ctrl+D
terraform console

# 2. One expression from a script
echo 'aws_s3_bucket.storefront.arn' | terraform console

# 3. An expression with backslashes, without the shell changing them
terraform console <<'EOF'
regex("\\.[^.]+$", "css/style.css")
EOF
```
- With `echo "…"` some shells turn `\\` into `\` before Terraform sees it, and you get `Invalid escape sequence`. The `<<'EOF'` form (with quotes around `EOF`) passes the text exactly as typed.
- **One expression per call when piping.** If you pipe several lines, the console evaluates them all but prints **only the last result**. To see several results, use the interactive console or one call per expression.

#### Typical uses
1. **Testing functions** before using them: `fileset`, `regex`, `lookup`, `cidrsubnet` (lesson 04), …
2. **Building `for` expressions step by step**: start with `k => k`, then `k => obj.key`, then the full URL.
3. **Inspecting state**: "what's the ARN / ID / endpoint of that resource?" without opening the AWS console.
4. **Debugging errors**: copy the failing expression from the error message into the console and take it apart.

#### Exam relevance
Know that `terraform console` exists, that it evaluates expressions **against the current state and configuration**, that it doesn't modify anything, and that it's used to test functions and expressions.

</details>

### 📎 Excursus: `for` expressions, step by step

A `for` expression takes a collection (list, set or map) and **builds a new one** from it. Think of it as "for every item in this, produce that".

> ⚠️ Not the same as `for_each`. `for_each` creates **resources** (one per item). A `for` expression creates a **value** (a list or map) and can be used anywhere a value is allowed: in `value`, `locals`, arguments, and even inside `for_each = { for … }`.

<details><summary>Structure, examples and common mistakes</summary>

#### 1. The structure
```
[ for <item> in <collection> : <result> ]                  → builds a LIST
{ for <key>, <value> in <collection> : <newkey> => <newvalue> }  → builds a MAP
```

Read it as a sentence:

| Part | Meaning |
|---|---|
| `[ … ]` or `{ … }` | **The brackets decide the result**: `[ ]` gives a list, `{ }` gives a map. |
| `for k, obj` | Names for the loop variables. **You choose the names**: `k`, `name`, `file`, … |
| `in aws_s3_object.site` | The collection to loop over. |
| `:` | "and for each item, produce …" |
| `k => "…"` | Only with `{ }`: the **new key** `=>` the **new value**. |
| `if <condition>` | Optional, at the end: skip items where it's false. |

#### 2. What the loop variables contain

This is the part that's easy to mix up. It depends on the collection **and** on whether you give one or two names:

| Loop over | One variable `for x in …` | Two variables `for a, b in …` |
|---|---|---|
| **list** `["x", "y"]` | `x` = element | `a` = index (0, 1, …), `b` = element |
| **set** `toset(["x", "y"])` | `x` = element | `a` = `b` = element |
| **map** `{ k1 = v1 }` | `x` = **value** (not the key!) | `a` = key, `b` = value |

`aws_s3_object.site` is a map (key = file name, value = the S3 object), so:
- `for k in aws_s3_object.site`: `k` is the whole S3 object. ❌ That was your first attempt.
- `for k, obj in aws_s3_object.site`: `k` = `"css/style.css"`, `obj` = the S3 object. ✅

#### 3. Taking the challenge line apart
```hcl
{ for k, obj in aws_s3_object.site : k => "http://${aws_s3_bucket_website_configuration.storefront.website_endpoint}/${obj.key}" }
│     │  │      │                    │    └──────────────────────────────── value: the URL, built from the endpoint + "/" + obj.key
│     │  │      │                    └── key of the new map: the file name
│     │  │      └── loop over the 7 S3 objects (a map, because of for_each)
│     │  └── obj = the S3 object (its attributes: key, etag, content_type, …)
│     └── k = the map key, e.g. "css/style.css"
└── { } → the result is a map
```
Round by round, Terraform does this:
```
k = "css/style.css"  obj.key = "css/style.css"  →  "css/style.css" = "http://…/css/style.css"
k = "error.html"     obj.key = "error.html"     →  "error.html"    = "http://…/error.html"
… 5 more times …
```

#### 4. Examples (all tested in `terraform console`)

**a) List → list: change every element**
```hcl
> [for g in ["pixel-knights", "space-llama"] : upper(g)]
["PIXEL-KNIGHTS", "SPACE-LLAMA"]
```

**b) List with index**
```hcl
> [for i, g in ["pixel-knights", "space-llama"] : "${i}: ${g}"]
["0: pixel-knights", "1: space-llama"]
```

**c) List → map: the element becomes the key**
```hcl
> { for g in ["pixel-knights", "space-llama"] : g => length(g) }
{ "pixel-knights" = 13, "space-llama" = 11 }
```

**d) Map → map: change every value (20 % sale)**
```hcl
> { for name, price in { pixel_knights = 20, space_llama = 15 } : name => price * 0.8 }
{ "pixel_knights" = 16, "space_llama" = 12 }
```

**e) Map → list, with a filter (`if`)**
```hcl
> [for name, price in { pixel_knights = 20, space_llama = 15, dungeon_bakery = 25 } : name if price < 21]
["pixel_knights", "space_llama"]
```

**f) Map → list of sentences**
```hcl
> [for name, price in { pixel_knights = 20, space_llama = 15 } : "${name} costs ${price} EUR"]
["pixel_knights costs 20 EUR", "space_llama costs 15 EUR"]
```

**g) On real state: filter the S3 objects by attribute**
```hcl
> [for k, obj in aws_s3_object.site : k if obj.content_type == "image/svg+xml"]
["images/dungeon-bakery.svg", "images/logo.svg", "images/pixel-knights.svg", "images/space-llama.svg"]
```

**h) Duplicate keys and grouping with `...`**
```hcl
> { for f in fileset("${path.module}/../site", "**") : dirname(f) => f }
Error: Duplicate object key: Two different items produced the key "images"

> { for f in fileset("${path.module}/../site", "**") : dirname(f) => f... }
{
  "."      = ["error.html", "index.html"]
  "css"    = ["css/style.css"]
  "images" = ["images/dungeon-bakery.svg", "images/logo.svg", "images/pixel-knights.svg", "images/space-llama.svg"]
}
```
Map keys must be unique. `...` after the value says "collect all values with the same key into a list".

**i) The trap: one variable over a map**
```hcl
> { for p in { pixel_knights = 20, space_llama = 15 } : p => p }
{ "15" = 15, "20" = 20 }      ← p is the price (the value), the game names are gone
```

#### 5. The pattern you'll use most: `for` inside `for_each`
`for_each` needs a map or set. A `for` expression often builds that map from something else (lesson 09):
```hcl
resource "aws_s3_object" "covers" {
  for_each = { for f in fileset("${path.module}/../site/images", "*.svg") : f => "images/${f}" }
  key      = each.value
  # …
}
```

#### 6. Checklist when a `for` expression doesn't work
1. **Brackets:** `[ ]` for a list, `{ }` with `=>` for a map. Are all of them closed, and not inside a string?
2. **Variables:** looping over a map? Then you need **two** names to get the key.
3. **Inside the loop**, use the loop variable (`obj.key`), not the resource again (`aws_s3_object.site.key`).
4. **Duplicate keys?** Add `...` or choose a different key.
5. **Test it** in `terraform console`, starting small: `{ for k, obj in X : k => k }`, then build up.

#### Try it yourself
```hcl
> [for n in [1, 2, 3] : n * 10]
> { for n in ["a", "bb", "ccc"] : n => length(n) }
> [for i, g in ["x", "y", "z"] : "${i}-${g}"]
> { for name, price in { a = 5, b = 50 } : name => price if price > 10 }
> keys(aws_s3_object.site)
> { for k, obj in aws_s3_object.site : k => obj.content_type }
```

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

New to `for` expressions or `terraform console`? Read the two excursuses below first.

<details><summary>Solution and results</summary>

```hcl
output "file_urls" {
  description = "File URLs"
  value       = { for k, obj in aws_s3_object.site : k => "http://${aws_s3_bucket_website_configuration.storefront.website_endpoint}/${obj.key}" }
}
```

Result (checked in `terraform console` against the deployed bucket):
```
"css/style.css"             = "http://little-gamestore-web-up-chicken.s3-website.eu-central-1.amazonaws.com/css/style.css"
"error.html"                = "http://…/error.html"
"images/dungeon-bakery.svg" = "http://…/images/dungeon-bakery.svg"
"images/logo.svg"           = "http://…/images/logo.svg"            ← curl: 200, image/svg+xml
"images/pixel-knights.svg"  = "http://…/images/pixel-knights.svg"
"images/space-llama.svg"    = "http://…/images/space-llama.svg"
"index.html"                = "http://…/index.html"
```

The mistakes on the way there, and what they teach:

| Attempt | Error | Lesson |
|---|---|---|
| `for_each` inside `output` | `Unsupported argument` | `for_each` only exists on `resource`, `data` and `module`. To produce many values, use a `for` **expression** inside `value`. |
| `fileset(aws_s3_object.site, …)` | wrong type | `fileset` takes a folder path. The resource is already a map you can loop over. |
| `for k in aws_s3_object.site : k => …` | `k` is a whole object | One variable over a map gives the **values**. You need two: `for k, obj in …`. |
| `aws_s3_object.site.key` | `Missing resource instance key` | A `for_each` resource is a map of 7 instances. Use the instance from the loop: `obj.key`. |
| `…/${obj.key}}"` | `Unclosed configuration block` | The `}` that closes the map ended up inside the string. Count your brackets. |

`k` and `obj.key` are always equal here, because `main.tf` uses the `for_each` key as the S3 key (`key = each.value`). `obj.key` is still the safer choice: it's the key AWS actually stored, and it stays right if you ever change `key` to, say, `"v2/${each.value}"`.

</details>

---

## Part 2: STACKIT

Work in `lessons/02-storefront/stackit/`. Same mission, same `../site` files, but a different cloud. And this time the cloud **can't do everything AWS did**.

> 💶 **Costs:** STACKIT has no free tier. Object Storage is billed per GB stored and transferred. For 7 small files that's a fraction of a cent, but **destroy at the end** anyway.

### What's different on STACKIT

STACKIT Object Storage speaks the S3 API, but not all of it. Compare what [the docs](https://docs.stackit.cloud/products/storage/object-storage/reference/supported-operations-on-buckets-and-objects/) list with what you used on AWS:

| AWS resource (Part 1) | On STACKIT |
|---|---|
| `aws_s3_bucket` | `stackit_objectstorage_bucket` (as in Lesson 01) |
| `aws_s3_bucket_public_access_block` | ❌ doesn't exist. There's no "block public access" switch, so a public **policy** is enough. |
| `aws_s3_bucket_website_configuration` | ❌ **no website hosting.** No index document, no error document, no website endpoint. |
| `aws_s3_bucket_policy` | ✅ supported ([docs](https://docs.stackit.cloud/products/storage/object-storage/how-tos/manage-bucket-policies/)). Created with the `aws.stackit` provider. |
| `aws_s3_object` with `for_each` | ✅ the same, with `provider = aws.stackit` |

So the shop will be reachable, but as plain public files: `https://<bucket>.object.storage.eu01.onstackit.cloud/index.html`. In exchange you get **HTTPS** for free, which the AWS website endpoint doesn't offer.

```
site/                         bucket (public read via policy)
├── index.html          ──►   index.html        ◄── https://<bucket>.object.storage.eu01.onstackit.cloud/index.html
├── error.html          ──►   error.html            (uploaded, but nobody serves it on errors)
├── css/style.css       ──►   css/style.css
└── images/*.svg        ──►   images/*.svg
```

### Step 1: Your turn: write the code

#### `versions.tf` and `providers.tf`

Copy them from `lessons/01-first-resource/stackit/`: the `stackit` provider plus the aliased `aws.stackit` provider that talks to the STACKIT endpoint. Nothing changes.

#### `main.tf`

| # | Resource type | Local name | What it should do |
|---|---------------|-----------|--------------------|
| 1 | `random_pet` | `suffix` | As before |
| 2 | `stackit_objectstorage_bucket` | `storefront` | Bucket `little-gamestore-web-<suffix>` |
| 3 | `stackit_objectstorage_credentials_group` | `uploader` | As in Lesson 01 (give it a name that's different from Lesson 01's, e.g. `little-gamestore-web-uploader`) |
| 4 | `stackit_objectstorage_credential` | `uploader` | As in Lesson 01 |
| 5 | `aws_s3_bucket_policy` | `public_read` | Everyone may read (`s3:GetObject`) all objects. **`provider = aws.stackit`** |
| 6 | `aws_s3_object` | `site` | **One block** with `for_each` over `../site`. **`provider = aws.stackit`** |

Also copy `locals { mime_types = … }` from the AWS part.

**#5: the bucket policy.** Almost the same as on AWS. Two things to think about:

```hcl
resource "aws_s3_bucket_policy" "public_read" {
  provider = # TODO
  bucket   = # TODO: which bucket attribute is the bucket's NAME? (Lesson 01: not `id`!)

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PublicReadGetObject"
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = # TODO: "arn:aws:s3:::<bucket name>/*"
    }]
  })
}
```

- **There's no `arn` attribute** on `stackit_objectstorage_bucket`. Build the ARN yourself with interpolation: `arn:aws:s3:::` + bucket name + `/*`. (STACKIT's docs show both their own format `urn:sgws:s3:::…` and the AWS format `arn:aws:s3:::…` in their examples. Start with the AWS format; if the policy is rejected, try the `urn:sgws` one.)
- **Do you still need `depends_on`?** On AWS it was there because of the public access block. Look at the table above and decide.

**#6: the objects.** It's the AWS block plus `provider = aws.stackit`, and the bucket **name** instead of `id`.

> 💡 You're now writing the **same** `for_each` + `fileset` + `lookup` logic a second time. Again: lesson 10 (modules) fixes this.

#### `outputs.tf`

```hcl
output "website_url" {
  description = "The Little Gamestore storefront on STACKIT"
  value       = # TODO: the bucket's url_virtual_hosted_style + "/index.html"
}
```
There's no website endpoint, but the bucket has two computed URL attributes, `url_path_style` and `url_virtual_hosted_style`. You don't know their exact format yet (trailing slash or not?), so check it in `terraform console` after the first apply and adjust the output if needed.

Optional: port your `file_urls` output from the AWS challenge.

📚 Docs:
- https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/objectstorage_bucket
- https://docs.stackit.cloud/products/storage/object-storage/how-tos/manage-bucket-policies/
- https://docs.stackit.cloud/products/storage/object-storage/basics/concepts/ (endpoints and URL styles)

### Step 2: Run the workflow

The same two-step apply as in Lesson 01, because `aws.stackit` needs the S3 key before it can plan anything:

```bash
cd lessons/02-storefront/stackit
terraform init
terraform fmt
terraform validate
terraform apply -target=stackit_objectstorage_credential.uploader
terraform plan        # how many resources? 
terraform apply
```

Then:
```bash
terraform console     # > stackit_objectstorage_bucket.storefront.url_virtual_hosted_style
terraform output
```
Open the `website_url` in the browser 🎉 Check the padlock: is it HTTPS?

> 🛠 **Troubleshooting** (from Lesson 01)
> - `InvalidAccessKeyId` / `403` right after creating the key: the key needs a few seconds to become active. Run `terraform apply` again.
> - Errors mentioning **checksum**: `export AWS_REQUEST_CHECKSUM_CALCULATION=when_required AWS_RESPONSE_CHECKSUM_VALIDATION=when_required` and apply again.
> - `MalformedPolicy` or similar on the policy: check the `Resource` (did you interpolate the name?) and compare with the STACKIT docs example. Tell me the exact error.

### Step 3: Experiment

Do these **before** you destroy:

1. **No website hosting, what does that mean in practice?** Open these and note what you get (page, XML error, status code):
   - `<bucket URL>/index.html`
   - `<bucket URL>/` (the root, without `index.html`)
   - `<bucket URL>/does-not-exist`

   Compare with AWS. Which two features of `aws_s3_bucket_website_configuration` are you missing? (Tip: `curl -i <url>` shows the status code and headers.)
2. **Path style vs virtual-hosted style:** open `<url_path_style>/index.html`. Does the page look the same? Then open `<url_path_style>/error.html` and `<url_virtual_hosted_style>/error.html`. One of them has no styling. Look at how `error.html` links its CSS (`/css/style.css`) compared to `index.html` (`css/style.css`) and explain why.
3. **Remove the policy:** comment out the `aws_s3_bucket_policy` block and run `apply`. Reload the page. Then restore it and apply again. What does that tell you about where the "public" setting lives?

### Step 4: 🧹 Destroy

```bash
terraform destroy
```

**When you're done, tell me "check lesson" and send your answers to the experiments.** Then you get the theory and exam corner (below).

### 🔎 Experiment results

| # | What you saw | Why |
|---|---|---|
| 1 | `/index.html` → 200. `/` and `/does-not-exist` → **403** `AccessDenied` (XML) | No website hosting, so no **index document** (`/` → `index.html`) and no **error document** ("GAME OVER"). 403 instead of 404, because the policy allows `s3:GetObject` but not `s3:ListBucket`: anonymous users aren't told whether a file exists. |
| 2 | path style: `index.html` styled, `error.html` **unstyled** | `index.html` links `css/style.css` (relative → stays inside `/<bucket>/`). `error.html` links `/css/style.css` (absolute → `https://object.storage.eu01.onstackit.cloud/css/style.css`, **no bucket name**, 403). With virtual-hosted style the bucket *is* the host, so both work. |
| 3 | policy removed → **everything 403**, objects unchanged | "Public" is a property of the **bucket policy**, which lives on the bucket and applies to its objects (`Resource = ".../*"`). The objects themselves have no public flag (STACKIT doesn't support writing ACLs). |

> ⚠️ When you test public access, use `curl` or a private browser window. A normal tab may show `index.html` from its cache although the server would already answer 403.

### 🧠 Theory: what you just used

**Same goal, different provider: Terraform is not "write once, run anywhere"**

Terraform the *tool* works with any cloud, but a *configuration* is tied to its providers. Moving the shop meant changing resource types, attributes and even the design:

| Concept | AWS | STACKIT |
|---|---|---|
| Bucket | `aws_s3_bucket` (`.id` = name, `.arn`) | `stackit_objectstorage_bucket` (`.name`; `.id` = `project_id,region,name`; no `arn`) |
| Credentials | your IAM user (profile `carlos-cli`) | `credentials_group` + `credential`, created by Terraform |
| Block public access | `aws_s3_bucket_public_access_block` | doesn't exist |
| Public read | bucket policy | bucket policy (through `aws.stackit`) |
| Website hosting (index / error doc) | `aws_s3_bucket_website_configuration` | ❌ not available |
| URL | `http://<bucket>.s3-website.<region>.amazonaws.com` (HTTP only) | `https://<bucket>.object.storage.eu01.onstackit.cloud/index.html` (HTTPS) |

What *does* carry over is the **logic**: `for_each` + `fileset` + `lookup`, `jsonencode` for the policy, outputs. That's what modules package up later (lesson 10).

**Where permissions live (S3 model)**

| Mechanism | Attached to | Notes |
|---|---|---|
| Bucket policy | the **bucket** | JSON, applies to objects via `Resource = "arn:aws:s3:::<bucket>/*"`. The modern way on AWS, the only way on STACKIT. |
| ACLs | bucket or single object | Old mechanism. AWS disables them by default on new buckets; STACKIT can only read them. |
| Public access block | bucket / account | AWS only. A safety switch *over* policies and ACLs. |

A missing object is reported as **403** unless the caller is allowed to list the bucket (`s3:ListBucket`), then it's 404. Same on AWS and STACKIT.

**URL styles**
- **Virtual-hosted:** `https://<bucket>.<endpoint>/<key>`: the bucket is the hostname, so `/` is the bucket root.
- **Path style:** `https://<endpoint>/<bucket>/<key>`: the bucket is the first path segment, so absolute links (`/css/...`) escape the bucket.
- `s3_use_path_style = true` in `providers.tf` only changes how the **provider** talks to the API. It doesn't affect how browsers reach your files.

**Use computed attributes instead of building strings by hand.** `url_virtual_hosted_style` is set by the provider after the bucket is created. Check its exact format in `terraform console` before using it (it already includes `https://` and has no trailing slash, so `"https://${...}"` gives `https://https://...`).

**Outputs are stored in state.** Changing an output expression doesn't change what `terraform output` shows until the next `apply`. That apply touches no resources; the plan shows only `Changes to Outputs`.

**Installing providers without downloading them** (you needed this because of `tls: bad record MAC`):

| Method | How | Use for |
|---|---|---|
| `terraform init -plugin-dir=<dir>` | one-off; Terraform looks **only** in that directory | quick fix, as you did |
| Plugin cache | `plugin_cache_dir` in `~/.terraformrc`, or `TF_PLUGIN_CACHE_DIR` | download each version once, reuse in every folder |
| Mirror | `terraform providers mirror <dir>` + `provider_installation { filesystem_mirror { … } }` in the CLI config | air-gapped / offline environments |

The lock file still applies in all three cases: the providers must match its checksums.

### 📝 Exam corner

1. True or false: a configuration written for AWS can be deployed to another cloud by changing only the `provider` block.
2. Terraform must run on a server without internet access. Name two ways to provide the providers.
3. Where do you configure a provider plugin cache that every working directory on your machine uses?
4. You change the expression of an output and run `terraform output`. It still shows the old value. Why, and how do you update it?
5. What is a *computed* attribute, and how can you find out its value and format before using it in an expression?
6. You delete the `aws_s3_bucket_policy` block and run `plan`. What does the plan show for the 7 `aws_s3_object` instances?

<details><summary>Answers</summary>

1. False. Resource types and arguments are provider-specific (`aws_s3_bucket` vs `stackit_objectstorage_bucket`), so the resources must be rewritten. Only the workflow and the language stay the same.
2. `terraform init -plugin-dir=<dir>`, or a filesystem/network mirror configured in `provider_installation` in the CLI config (`~/.terraformrc`), filled with `terraform providers mirror`.
3. In the CLI configuration file `~/.terraformrc` (`plugin_cache_dir = "..."`), or with the environment variable `TF_PLUGIN_CACHE_DIR`.
4. Output values are stored in state and only recalculated during `apply`. Run `terraform apply`: it shows `Changes to Outputs` and changes no resources.
5. An attribute the provider sets (often after creation), e.g. `url_virtual_hosted_style`, `arn`, `id`. In `plan` it shows `(known after apply)`. After apply, inspect it with `terraform console` or `terraform state show`.
6. Nothing: they're unchanged. Only the policy is destroyed (`1 to destroy`). The public setting isn't part of the objects.

</details>

### 🧪 Challenge (optional)

Browsers can cache the game covers, but the HTML should always be fresh. Give every object a `cache_control` header: `"public, max-age=86400"` for everything under `images/`, `"no-cache"` for the rest. Use a **conditional expression** (`condition ? value_if_true : value_if_false`) with `startswith(each.value, "images/")`, and test it in `terraform console` first. After `apply`, check with `curl -I <url>` that the `Cache-Control` header is there. How many objects does `plan` change, and is it an update or a replacement? Destroy afterwards.
