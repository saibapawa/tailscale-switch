# Contributing

Thanks for helping. Bug reports, ideas and fixes are all welcome.

1. For anything big, open an issue first so we can agree on it before you build it.
2. Fork and clone the repository, then turn on the commit checks once:
   `git config core.hooksPath scripts/hooks`. They need `brew install gitleaks zstd`, and look for
   secrets and personal details before each commit.
3. Make your change with tests. `./build.sh test` and `./build.sh` must both pass.
4. If it changes how the card looks, redraw the pictures: run the built app's executable with
   `--render-docs docs/images`. `--render-icon App/Assets.xcassets/AppIcon.appiconset` redraws the icon.
5. Don't use Tailscale's logo, and don't commit your Apple team ID.
6. Use your GitHub private email for commits (GitHub → Settings → Emails → **Keep my email
   addresses private**).
7. Open a pull request saying what changed and why. The maintainer approves every change before
   it's merged.

By contributing you agree your work is released under the [MIT license](LICENSE), and to follow the
[code of conduct](CODE_OF_CONDUCT.md).
