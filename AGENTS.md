# Agent notes

- **Before you change anything, read the [framework goals](https://github.com/jtrefry/rattle-framework/blob/main/docs/goals.md) and [how the libraries fit together](https://github.com/jtrefry/rattle-framework/blob/main/docs/dependencies.md).** If a change works against them, stop and raise it.
- Follow the [rules for every library](https://github.com/jtrefry/rattle-framework/blob/main/AGENTS.md).
- Its one job: read forms with files. Anything else belongs in another library.
- It may depend on `axum-core` and `rattle-framework-base`, and nothing else. Only the example and the tests may use `axum`.
- Everything in a form comes from a stranger. Never use a file name from it as a path, and never read anything without a limit.
- Do not guess what a badly written form means. Refuse it with `400`. Two programs that guess differently are a way for an attack to get past one of them.
- The contract of `last_of_path` says that a file's name never has a folder or a line break in it. Those of `at_most`, `parts` and `within` say that each keeps the limit it is given and changes no other. Tests check that an upload stops there.
- `README.md` shows `examples/photos.rt`. CI fails if they differ.
- A change is done when `bazel test //...` and `scripts/check_curl.sh bazel-bin/photos` pass on Linux. The script needs `strace`, to check that a file is safe from a power cut before the answer goes out.
