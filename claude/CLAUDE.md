# Environment

## asdf manages language runtimes

Go, Node.js, Python, Ruby, Rust, Flutter, Neovim, gcloud and firebase are
installed with asdf, not Homebrew. `~/.tool-versions` sets the defaults and a
project's own `.tool-versions` overrides them.

- To add or change a runtime version, use `asdf install` and edit
  `.tool-versions`. Don't `brew install` a runtime or use another version
  manager such as nvm or pyenv.
- Commands run through asdf shims in `~/.asdf/shims`, so the version follows the
  directory the command runs in.
- After installing a package that provides a new executable, such as
  `go install` or `npm install -g`, run `asdf reshim`.

## direnv loads project environments

Some projects keep their environment variables in `.envrc`. Hooks in
`settings.json` run `direnv export` when a session starts, when the working
directory changes, and when `.envrc` or `.env` changes, so your Bash commands
already have the project's environment.

- If a variable you expect is missing, check `direnv status`. As a fallback,
  run the command as `direnv exec . <command>`.
- If direnv reports that `.envrc` is blocked, ask before running
  `direnv allow`.
- Don't print the values of variables that `.envrc` sets. They may be secrets.
