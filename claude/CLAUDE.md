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
