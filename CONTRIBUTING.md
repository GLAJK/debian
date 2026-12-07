# Contributing

Thanks for taking an interest in Debian KDE Setup. Bug reports and focused pull requests are welcome.

## Reporting a problem

Open an issue with the bug report form. It asks for the version, your release and the full terminal output, which is usually enough to reproduce a problem. Security problems belong in a private report: see [SECURITY.md](SECURITY.md).

## Making a change

1. Fork the repository and create a branch from `main`.
2. Make the change, keeping it focused on one thing.
3. Run the checks:

   ```bash
   shellcheck -S warning -x install.sh lib/*.sh scripts/*.sh tests/*.sh
   bash tests/test.sh
   ```

4. Add a line to [CHANGELOG.md](CHANGELOG.md) and open a pull request.

## Guidelines

- Scripts use Bash with `set -Eeuo pipefail`; quote variables and prefer the helpers in `lib/` or `install.sh` over ad-hoc code.
- Anything that edits a system file must make a backup first and be safe to run twice.
- Say which distribution, release and hardware you tested on. Changes that only pass the unit tests are fine, but say so.
- Commit messages are short and in the imperative mood, for example `Add OpenCL prompt`.
