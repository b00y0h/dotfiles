# Dotfiles

My macOS development environment, managed with [chezmoi](https://www.chezmoi.io/).

## Features

- 🍺 **Homebrew** package management with automatic installation
- 💻 **Neovim** configuration with plugins
- 🐚 **Zsh** with Oh My Zsh and custom themes
- 🔧 **Dev tools** pre-configured: fzf, atuin, git, aws-cli, and more
- 🍎 **macOS** system preferences automation
- 🔐 **Secure** credential handling (excluded from version control)

## Quick Start

### Fresh Mac Setup (One Command)

```bash
curl -fsSL https://raw.githubusercontent.com/b00y0h/dotfiles/main/install.sh | bash
```

This will:
1. Install chezmoi
2. Clone this repository
3. Install Homebrew (if needed)
4. Install Oh My Zsh (if needed)
5. Install all packages from the `Brewfile`
6. Set up development tools (fzf, atuin, etc.)
7. Apply dotfiles to your system

### What Gets Installed

Everything comes from the `Brewfile`, installed with `brew bundle`:
- Homebrew taps, command-line tools (formulae) and apps (casks)
- Global npm, cargo and uv packages
- Apps install into `~/Tools` instead of `/Applications` (`cask_args appdir`)

chezmoi re-runs the install whenever the `Brewfile` changes, so a package
added on one Mac lands on the others at the next `chezmoi apply`.
`brew bundle` only installs what's missing; it never removes anything.

### Updating the package list

After installing or removing something with Homebrew, refresh the list:

```bash
brewdump          # regenerates ~/Brewfile and re-adds it to chezmoi
chezmoi cd && git commit -am "Update Brewfile" && git push
```

`brewdump` (in `aliases.zsh`) skips VS Code extensions and keeps the
`~/Tools` setting. To install the list by hand: `brew bundle --file=~/Brewfile`.

### Manual Steps After Setup

Some things require manual setup (because they contain secrets):

```bash
# 1. NPM authentication
npm login

# 2. GitHub CLI
gh auth login

# 3. AWS credentials
aws configure sso

# 4. SSH keys
ssh-keygen -t ed25519 -C "your_email@example.com"
gh ssh-key add ~/.ssh/id_ed25519.pub
```

## Daily Usage

### Update Dotfiles

Pull latest changes from this repo and apply:

```bash
chezmoi update
```

### Edit Config Files

Edit and automatically apply changes:

```bash
chezmoi edit ~/.zshrc
chezmoi edit ~/.config/nvim/init.lua
```

### Add New Files

Track a new file:

```bash
chezmoi add ~/.gitconfig
```

### Sync Changes to GitHub

After making local changes:

```bash
chezmoi cd
git add .
git commit -m "Update config"
git push
```

## What's Included

### Shell Configuration
- `.zshrc` - Main shell configuration
- `.oh-my-zsh-custom/` - Custom aliases, themes, and plugins
  - `aliases.zsh` - Custom command aliases
  - `zshrc-custom.zsh` - Additional shell customizations

### Editor
- `.config/nvim/` - Complete Neovim configuration with LSP, plugins, and themes

### Git
- `.gitconfig` - Git global configuration (a template: signing and work settings depend on which files the Mac has)
- `.gitignore_global` - Global ignore patterns

### System Setup
- `Brewfile` - Homebrew packages and apps (installed with `brew bundle`)
- `.osx` - macOS system preferences and defaults (offered once per Mac, or run `~/.osx`)
- `run_onchange_after_35-macos-defaults.sh.tmpl` - Small macOS settings that reach every Mac at its next `chezmoi update`

### SSH
- `.ssh/config` - SSH connection configuration
- Public keys (private keys are excluded)

## Security

Sensitive files are automatically excluded via `.chezmoiignore`:
- `.npmrc` (NPM tokens)
- `.netrc` (API credentials)
- `.git-credentials` (GitHub tokens)
- `.aws/credentials` (AWS keys)
- `.ssh/id_*` (Private SSH keys)

These must be set up manually on each machine.

## How It Works

This setup uses [chezmoi](https://www.chezmoi.io/) with automatic run scripts:

1. `run_once_before_*` - Run once before applying dotfiles (install Homebrew, oh-my-zsh)
2. `run_onchange_after_*` - Run when file content changes (install packages, apply small macOS settings)
3. `run_once_after_*` - Run once after applying (setup tools, show manual steps)

When you run `chezmoi init --apply`, all these scripts execute automatically in order.

## Customization

Fork this repo and customize:

1. Update the `Brewfile` with your preferred packages
2. Modify `.osx` for your macOS preferences
3. Customize `.zshrc` and aliases
4. Update `install.sh` to point to your fork:
   ```bash
   GITHUB_USER="your-username"
   ```

## Troubleshooting

### See what would change

```bash
chezmoi diff
```

### Conflicts between source and destination

```bash
# Prefer your current file (update chezmoi source)
chezmoi add ~/.zshrc

# Prefer chezmoi source (overwrite local file)
chezmoi apply --force
```

### Start over

```bash
rm -rf ~/.local/share/chezmoi
curl -fsSL https://raw.githubusercontent.com/b00y0h/dotfiles/main/install.sh | bash
```

## Resources

- [Chezmoi Documentation](https://www.chezmoi.io/)
- [My .osx inspiration](https://mths.be/osx)
- [Oh My Zsh](https://ohmyz.sh/)

## License

Feel free to use anything from this repo for your own dotfiles!
