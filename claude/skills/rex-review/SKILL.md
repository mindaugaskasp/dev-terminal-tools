---
name: rex-review
description: Opens a tuicr Review tab in Rex so the user can review your uncommitted changes. Use when a reviewable piece of work is finished in a git repository while you run inside Rex ($REX_BLOCK is set), or when the user asks to review your changes.
---

<!-- Installed by dev-terminal-tools (install.sh). Remove with ./uninstall.sh rex-review-agent-skill. -->

# Review in Rex

A **review** is the user reading your finished change in tuicr before it is
committed. The Review tab shows the working tree's uncommitted changes and
closes itself once they are committed.

## 1. Check the work is reviewable

Reviewable means all of these hold:

- `$REX_BLOCK` is set, so you are inside a Rex terminal. If it is unset, this
  skill ends here.
- `git status --porcelain` in the repository lists your changes.
- The change is finished: it does what was asked, and the checks you ran
  (build, tests, lint) pass.

Open one review per finished change, after the last edit of the task.

## 2. Open the Review tab

```sh
rex-review open --no-focus "$(git rev-parse --show-toplevel)"
```

Done when it prints `opened a review tab` or `a review tab is already open`.
It keeps one tab per repository, so running it again is safe.

If `rex-review` is not on PATH, open tuicr directly. This tab stays open until
the user quits tuicr with `:q`:

```sh
rex window new Review -c "$(git rev-parse --show-toplevel)" --focus=false -- tuicr -w
```

If `rex` or `tuicr` is missing too, tell the user which one, and skip the review.

## 3. Hand over

End your reply with one line saying a Review tab is open in Rex, and how to
answer it: in tuicr, `c` comments on a line, `y` copies the review to paste
here, and `e` opens the focused file in yazi.

## 4. Apply a pasted review

A pasted tuicr review is a list of comments, each tied to a file and line.
Treat every comment as a requested change: make it, or answer it when it is a
question. Done when each comment has a change or an answer, listed in your
reply by `file:line`. The Review tab shows the new diff when the user presses
`r`.

## Committing

Commit when the user asks for it. The commit closes the Review tab by itself.
