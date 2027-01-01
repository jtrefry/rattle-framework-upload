<p align="center">
  <img src="docs/brand/banner.jpg" width="100%" alt="rattle-framework-upload: File uploads that never fill up your server's memory. The picture is of Cloudrunner, a white and red rattlesnake above the clouds.">
</p>

<h1 align="center">rattle-framework-upload</h1>

<p align="center">
  <b>File uploads for your <a href="https://github.com/anthropics/rattle">Rattle</a> server.</b>
</p>

<p align="center">
  <a href="https://github.com/jtrefry/rattle-framework-upload/actions/workflows/test.yml"><img src="https://github.com/jtrefry/rattle-framework-upload/actions/workflows/test.yml/badge.svg?branch=main" alt="Tests"></a>
  <img src="https://img.shields.io/badge/never_panics-proved-12a071" alt="Never panics: proved">
  <img src="https://img.shields.io/badge/status-research_preview-orange" alt="Status: research preview">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
</p>

<p align="center">
  <a href="#the-design">The design</a> · <a href="#an-example">Example</a> · <a href="#what-is-included">What is included</a> · <a href="#how-do-i-add-this-library-to-my-app">How do I add this library to my app?</a> · <a href="https://github.com/jtrefry/rattle-framework">All libraries</a>
</p>

## The design

A form on a web page can contain files, such as photos. This library reads such a form one part at a time. Your handler looks at each field or file and decides what to do with it. A file is written to the disk while it arrives, so it is never completely in memory.

**Building an app?** Start with a framework: [rattle-framework-web](https://github.com/jtrefry/rattle-framework-web) for websites, or [rattle-framework-api](https://github.com/jtrefry/rattle-framework-api) for JSON APIs. You can add this library to either one.

## Why it is built this way

Uploads are risky for a server, because a stranger decides what to send:

- **A very large file can fill the memory or the disk.** So every form has limits, and a file that is too large is refused.
- **A file name such as `../../app/config` can overwrite your own files.** So the library gives each file a new random name, and never uses the visitor's name on your server.
- **A form can stop in the middle.** So a file is deleted again unless your handler says that everything was fine.

It is a separate library because most apps do not accept files, and they do not need this code.

## An example

This program shows a form with a caption and a photo, and saves the photo.

```rust
#![dialect(Rust)]
#![never_panics]

use std::fs;
use std::path::Path;
use std::process::ExitCode;

use axum::{routes, with, HttpError, ServeConfig, With};
use upload::Upload;

const FOLDER: &str = "uploads";
const FORM: &str = r#"<!DOCTYPE html>
<title>Photos</title>
<form method="post" action="/photos" enctype="multipart/form-data">
  <input name="caption" placeholder="Caption">
  <input name="photo" type="file" required>
  <button>Send</button>
</form>
"#;

fn page() -> With<&'static str> {
    with(FORM).header("Content-Type", "text/html; charset=utf-8")
}

fn add(mut form: Upload) -> Result<String, HttpError> {
    let mut caption = String::new();
    let mut photo = None;
    while let Some(mut part) = form.next()? {
        match part.name() {
            "caption" => caption = part.text()?,
            // At most 5 MB. A larger file is refused.
            "photo" => photo = Some(part.save_in(Path::new(FOLDER), 5_000_000)?),
            _ => {}
        }
    }
    let photo = photo.ok_or_else(|| HttpError::bad_request("choose a photo"))?;
    let bytes = photo.bytes();
    // Without `keep`, the file is deleted again. A real app saves this name.
    let name = photo.keep();
    Ok(format!("{caption}: {bytes} bytes, saved as {name}\n"))
}

struct App;

routes! { App {
    GET "/" public => page,
    // A real app would let only people who are signed in do this.
    POST "/photos" public => add,
} }

fn main() -> ExitCode {
    let _ = fs::create_dir(FOLDER);
    axum::exit(axum::run(App, ([127, 0, 0, 1], 8080).into(), ServeConfig::new()))
}
```

Run it and open <http://localhost:8080>. CI builds this program on every change, and the compiler proves that it cannot panic. CI also sends files to it with `curl` and checks that they arrive unchanged.

## What is included

| Name | What it does |
|---|---|
| `Upload` | The form, as an argument of your handler |
| `next` | Returns the next field or file. If the visitor did not choose a file, there is no part for it |
| `at_most`, `parts`, `within` | Changes the limits of the form. Call them before `next` |
| `part.name()` | The name of the field in your HTML |
| `part.text()` | The text of a field, up to 64 KB |
| `part.save_in(folder, most)` | Saves a file with a random name in a folder that exists. `most` is the largest size in bytes |
| `saved.keep()` | Keeps the file and returns its name. Without this, the file is deleted again |
| `part.bytes(most)`, `part.read` | Reads the content into memory, all at once or in pieces, if you do not want to save a file |
| `part.file_name()`, `part.content_type()` | What the visitor's browser says about the file. Do not trust either of them |

## The limits

| Limit | Default | What happens |
|---|---|---|
| Size of the whole form | 10 MB | `413`, before any of it is read |
| Size of one file | You choose, in `save_in` | `413`, and the file is deleted |
| Number of fields and files | 100 | `413` |
| Time for the whole form to arrive | 5 minutes | `408` |

The server's own limit for a request body does not apply to these forms.

## What to do with the files

- **Save the name that `keep` returns** with your own data, for example with [rattle-framework-store](https://github.com/jtrefry/rattle-framework-store). Do this last. If the server crashes before that, an unused file can be left in the folder.
- **Check who is calling first.** Make `SignedIn` or `ApiKey` the first argument of your handler. The server then refuses strangers before it reads their files.
- **Be careful when you send a file to other visitors.** A file that claims to be a photo can contain a web page with scripts. Send a `Content-Type` that you chose yourself, and the headers `X-Content-Type-Options: nosniff` and `Content-Disposition: attachment`.

If a form is not written correctly, for example if it names a field twice, it is refused with `400`. The library does not try to guess what was meant.

## How do I add this library to my app?

You can add this library in two ways. If you created the app with rattle-framework, the script adds the library for you. If you set up the app by hand, you name the Bazel module `rattle_framework_upload` and point it at a local clone. The shared registry and clone instructions live on the start page, so every library uses the same steps.

### How do I add it with the script?

If you created your app with [rattle-framework](https://github.com/jtrefry/rattle-framework/blob/main/docs/start.md), run this command in the app's folder:

```sh
python3 libs/rattle-framework/scripts/app.py add upload
```

The script also adds any other libraries that this one needs.

### How do I add it from a local clone?

If you set up your app by hand, put a clone of this library next to the app. Then add this to `MODULE.bazel`, and add `@rattle_framework_upload//:upload` to the `deps` in `BUILD.bazel`:

```
bazel_dep(name = "rattle_framework_upload")
local_path_override(
    module_name = "rattle_framework_upload",
    path = "../rattle-framework-upload",
)
```

This tells Bazel that the module is `rattle_framework_upload`, and that the source is the sibling folder `../rattle-framework-upload`.

### Where are the shared registry and clone instructions?

This library also needs `rattle-framework-base`, `rattle-framework-http`, `rattle-framework-json`, and `rattle-framework-axum`. [Start an app](https://github.com/jtrefry/rattle-framework/blob/main/docs/start.md) explains how to clone those libraries, and how a hand-built app can get a listed library from the unofficial community registry.

## See it in a real game

[![A hiker on a forest path at a coiled golden rattlesnake, with a red ring that shows how far it can bite.](https://raw.githubusercontent.com/jtrefry/rattle-trail/main/docs/images/trail.jpg)](https://rattletrail.com)

**[Play Rattle Trail now](https://rattletrail.com)**, free in your browser. It is a multiplayer 3D game, and the showcase for the whole family. The game does not use this library. The [game's code](https://github.com/jtrefry/rattle-trail) is open too.

## Before you use it in production

- **Rattle is a research preview.** Anthropic says that it has not been security audited and should not be used in production. The same is true of this library.
- **Know what the proof covers.** The compiler proves that this library is memory safe and can never panic. It also proves that a file's name never has a `/`, a `\` or a line break in it, and that `at_most`, `parts` and `within` keep exactly the limits that you set. `keep` gives back the same name that `name` does. For everything else, such as stopping an upload at a limit, we use tests to check that the library does the right thing. [Rattle's threat model](https://github.com/anthropics/rattle/blob/main/rattle/docs/THREAT_MODEL.md) explains what the proofs assume.
- **Running out of memory** still stops the program.

## More

This is one of the small libraries that make up [rattle-framework](https://github.com/jtrefry/rattle-framework). Its documentation explains [the goals](https://github.com/jtrefry/rattle-framework/blob/main/docs/goals.md), [how the libraries fit together](https://github.com/jtrefry/rattle-framework/blob/main/docs/dependencies.md), and [every feature you can use today](https://github.com/jtrefry/rattle-framework/blob/main/docs/features.md).

To work on this library, start with [AGENTS.md](AGENTS.md). Run the tests with `bazel test //...` on x86-64 Linux.

The snake at the top is Cloudrunner. It was drawn with the tools of [Rattle Trail](https://github.com/jtrefry/rattle-trail), and is not in the game yet.

MIT License. See [LICENSE](LICENSE). An independent project, not affiliated with Anthropic.
